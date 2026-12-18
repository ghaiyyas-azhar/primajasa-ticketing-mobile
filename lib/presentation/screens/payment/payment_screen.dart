import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../app.dart';
import '../../../core/api_client.dart';
import '../../../core/config.dart';
import '../../../core/formatters.dart';
import '../../../core/theme.dart';
import '../../../data/models/booking.dart';
import '../../../data/models/payment.dart';
import '../../../data/models/schedule.dart';
import '../../widgets/status_pill.dart';

/// Payment screen: creates/reuses the payment (`POST /payments/{booking}`,
/// idempotent), opens Midtrans Snap in an in-app webview, polls
/// `GET /payments/{payment}/status` and supports retry.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.bookingId, this.booking});

  final int bookingId;

  final Booking? booking;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  Payment? _payment;

  Booking? _booking;

  bool _loading = false;

  bool _retrying = false;

  bool _openingSnap = false;

  Object? _error;

  /// True while any request or Snap session is in flight.
  ///
  /// Every action button reads this before firing, so a double tap (or a tap
  /// on "Periksa Status" while a load is still running) is dropped instead of
  /// starting a second parallel request.
  bool get _busy => _loading || _retrying || _openingSnap;

  bool get _deadlinePassed {
    final deadline = _booking?.paymentDeadline;
    return deadline != null && !deadline.isAfter(DateTime.now());
  }

  @override
  void initState() {
    super.initState();
    _booking = widget.booking;
    _load();
  }

  Future<void> _load() async {
    if (_busy) return;

    final repos = context.read<AppRepositories>();

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Both values come from the server on every load: the booking carries
      // the payment window the backend actually enforces (reusing the one
      // handed over by the previous screen would keep showing a deadline
      // that has already been extended or has already passed), and the
      // payment endpoint is idempotent so a re-entry cannot double-order.
      final booking = await repos.bookings.detail(widget.bookingId);

      if (!mounted) return;

      // A booking that already holds a ticket must never reach the payment
      // endpoint: the backend now answers 422 for it, and re-issuing a Snap
      // window for a settled booking is exactly the stale "Bayar Sekarang"
      // screen this guard exists to prevent.
      if (booking.hasTicket) {
        setState(() {
          _booking = booking;
          _payment = booking.payment;
          _loading = false;
        });
        return;
      }

      final payment = await repos.payments.createForBooking(widget.bookingId);

      if (!mounted) return;

      setState(() {
        _booking = booking;
        _payment = payment;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _openSnap() async {
    if (_busy) return;

    if (_booking?.isPaid ?? false) {
      _showMessage('Pembayaran ini sudah berhasil. Silakan lihat tiket Anda.');
      return;
    }

    final payment = _payment;
    if (payment == null || payment.snapToken.isEmpty) {
      _showMessage('Snap token tidak tersedia. Coba lagi nanti.');
      return;
    }

    final repos = context.read<AppRepositories>();

    setState(() => _openingSnap = true);

    Payment? result;
    try {
      result = await Navigator.of(context).push<Payment>(
        MaterialPageRoute(
          builder: (_) => _SnapWebviewScreen(
            snapUrl: AppConfig.snapUrl(payment.snapToken),
            paymentId: payment.paymentId,
            repos: repos,
          ),
        ),
      );
    } finally {
      // The flag has to be cleared before the reload below, otherwise the
      // `_busy` guard in `_load` would swallow it.
      _openingSnap = false;
      if (mounted) setState(() {});
    }

    if (!mounted) return;

    if (result != null && result.isSuccess) {
      _goToPostPayment();
      return;
    }

    await _load();
  }

  /// Leave the payment flow for a stack that has no stale payment screen
  /// underneath.
  ///
  /// `goNamed(history)` clears the seat map / booking form / payment routes,
  /// and Booking Detail is then pushed on top of the history tab — so Back
  /// from Booking Detail lands on Booking History instead of a payment screen
  /// that still offers "Bayar Sekarang".
  void _goToPostPayment() {
    context.goNamed(Routes.history);
    context.pushNamed(
      Routes.bookingDetail,
      pathParameters: {'id': '${widget.bookingId}'},
    );
  }

  Future<void> _retry() async {
    if (_busy) return;

    final payment = _payment;
    if (payment == null) return;

    final repos = context.read<AppRepositories>();

    setState(() => _retrying = true);

    Object? failure;

    try {
      final newPayment = await repos.payments.retry(payment.paymentId);
      if (mounted) {
        setState(() => _payment = newPayment);
        _showMessage('Snap token berhasil dibuat ulang.');
      }
    } on ApiException catch (e) {
      failure = e;
    } finally {
      _retrying = false;
      if (mounted) setState(() {});
    }

    if (failure == null) return;
    if (!mounted) return;

    _showMessage(_describe(failure));

    // The refusal usually means the server moved on (the window closed, or
    // the payment settled elsewhere). Re-read so the buttons below match
    // what the backend will actually accept.
    await _load();
  }

  /// User-facing text for a failed request.
  ///
  /// A 422 puts the actionable sentence in `errors`, never in `message` —
  /// reading `message` alone would show "Validation failed." instead of the
  /// reason the payment was refused.
  String _describe(Object error) {
    if (error is! ApiException) return error.toString();

    final detail = _firstFieldError(error, 'booking') ??
        _firstFieldError(error, 'payment');

    if (detail != null) return detail;

    if (error.isRateLimited) {
      return 'Terlalu banyak permintaan. Tunggu beberapa saat lalu coba lagi.';
    }

    if (error.isConflict) {
      return '${error.message} Muat ulang untuk melihat status terbaru.';
    }

    return error.message;
  }

  String? _firstFieldError(ApiException error, String field) {
    final messages = error.fieldErrors[field];
    if (messages == null || messages.isEmpty) return null;
    return messages.first;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: AppTheme.spaceLG),
            Text('Menyiapkan pembayaran…', style: AppText.subtitle),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceXXXL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  size: 40,
                  color: AppTheme.error,
                ),
              ),
              const SizedBox(height: AppTheme.spaceXXL),
              const Text('Gagal memuat data', style: AppText.title),
              const SizedBox(height: AppTheme.spaceSM),
              Text(
                _describe(_error!),
                style: AppText.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppTheme.spaceXXL),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Coba Lagi'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final payment = _payment;
    final hasTicket = _booking?.hasTicket ?? false;
    if (payment == null && !hasTicket) {
      return const Center(
        child: Text('Data pembayaran tidak tersedia.', style: AppText.subtitle),
      );
    }

    final amount = _booking?.totalPrice ?? payment?.amount ?? 0;

    return ListView(
      padding: const EdgeInsets.all(AppTheme.spaceLG),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spaceLG),
            child: Column(
              children: [
                _Row('Kode Booking', _booking?.bookingCode ?? '-'),
                const Divider(height: AppTheme.spaceXXL),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Status Pembayaran', style: AppText.subtitle),
                    payment != null
                        ? StatusPill.payment(payment.paymentStatus)
                        : StatusPill.booking(_booking?.bookingStatus ?? ''),
                  ],
                ),
                const Divider(height: AppTheme.spaceXXL),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Tagihan', style: AppText.body),
                    Text(
                      Fmt.idr(amount),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
                if (_booking?.schedule != null) ...[
                  const SizedBox(height: AppTheme.spaceMD),
                  _TripRow(schedule: _booking!.schedule!),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTheme.spaceMD),
        _Notice(text: _windowText, tone: AppTheme.primary),
        const SizedBox(height: AppTheme.spaceXXL),
        ..._buildActions(payment),
      ],
    );
  }

  /// Authoritative payment window, read from the booking the server just
  /// returned. The old copy said "Batas waktu 15 menit" no matter what the
  /// backend actually enforces.
  String get _windowText {
    const gateway = 'Pembayaran melalui Midtrans (Virtual Account, QRIS, dan '
        'metode lainnya).';
    final deadline = _booking?.paymentDeadline;

    if (deadline == null) return gateway;

    if (!deadline.isAfter(DateTime.now())) {
      return '$gateway Batas waktu pembayaran sudah lewat.';
    }

    final minutes = deadline.difference(DateTime.now()).inMinutes;
    final left = minutes < 1 ? 'kurang dari 1 menit' : '$minutes menit';
    return '$gateway Sisa waktu $left (batas ${Fmt.time(deadline)}).';
  }

  String _statusLabel(Payment payment) {
    switch (payment.paymentStatus) {
      case 'paid':
        return 'berhasil';
      case 'failed':
        return 'gagal';
      case 'expired':
        return 'kedaluwarsa';
      case 'cancelled':
        return 'dibatalkan';
      case 'refunded':
        return 'dikembalikan';
      default:
        return 'menunggu pembayaran';
    }
  }

  List<Widget> _buildActions(Payment? payment) {
    // A settled booking only ever offers the ticket: no "Bayar Sekarang",
    // no retry, no status pull — the backend refuses payment initiation for
    // it now, so those buttons would only produce a 422.
    if ((_booking?.hasTicket ?? false) || payment?.isSuccess == true) {
      return [
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _busy
                ? null
                : () => _goToPostPayment(),
            icon: const Icon(Icons.confirmation_number_rounded),
            label: const Text('Lihat Tiket'),
          ),
        ),
      ];
    }

    if (payment == null) {
      return const [];
    }

    final actions = <Widget>[];

    if (_deadlinePassed) {
      // The backend answers 422 for both create and retry once the window is
      // closed, so offering a button here would only produce an error.
      actions.add(
        const _Notice(
          text: 'Batas waktu pembayaran sudah lewat. Buat booking baru untuk '
              'memesan kembali.',
          tone: AppTheme.error,
        ),
      );
    } else if (payment.isRetryable && payment.snapToken.isNotEmpty) {
      actions.add(
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _busy ? null : _openSnap,
            icon: const Icon(Icons.payment_rounded),
            label: Text(payment.isFailed ? 'Bayar Ulang' : 'Bayar Sekarang'),
          ),
        ),
      );
    } else if (payment.isRetryable) {
      actions.add(
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _busy ? null : _retry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Buat Snap Token Baru'),
          ),
        ),
      );
    } else {
      actions.add(
        _Notice(
          text: 'Pembayaran ini sudah ${_statusLabel(payment)}. Silakan buat '
              'booking baru untuk memesan kembali.',
          tone: AppTheme.error,
        ),
      );
    }

    actions.add(const SizedBox(height: AppTheme.spaceMD));
    actions.add(
      SizedBox(
        height: 52,
        child: OutlinedButton.icon(
          onPressed: _busy ? null : _load,
          icon: const Icon(Icons.sync_rounded),
          label: const Text('Periksa Status Pembayaran'),
        ),
      ),
    );

    return actions;
  }
}

/// Inline informational banner used for the payment window and for terminal
/// payment states.
class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.tone});

  final String text;

  final Color tone;

  @override
  Widget build(BuildContext context) {
    final isError = tone == AppTheme.error;

    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceMD),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFDECEC) : AppTheme.primaryLight,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
      ),
      child: Row(
        children: [
          Icon(
            isError
                ? Icons.warning_amber_rounded
                : Icons.info_outline_rounded,
            size: 18,
            color: tone,
          ),
          const SizedBox(width: AppTheme.spaceSM),
          Expanded(
            child: Text(
              text,
              style: AppText.caption.copyWith(color: tone),
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;

  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppText.subtitle),
        Text(value, style: AppText.bodyMedium),
      ],
    );
  }
}

class _TripRow extends StatelessWidget {
  const _TripRow({required this.schedule});

  final Schedule schedule;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: AppTheme.spaceMD),
      padding: const EdgeInsets.all(AppTheme.spaceMD),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              schedule.originLabel,
              style: AppText.bodyMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppTheme.spaceSM),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: AppTheme.textSecondary,
            ),
          ),
          Expanded(
            child: Text(
              schedule.destinationLabel,
              textAlign: TextAlign.end,
              style: AppText.bodyMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen Midtrans Snap webview. Polls payment status every few seconds
/// and pops with the terminal [Payment] once the transaction settles
/// (paid/expired/failed/cancelled/refunded).
class _SnapWebviewScreen extends StatefulWidget {
  const _SnapWebviewScreen({
    required this.snapUrl,
    required this.paymentId,
    required this.repos,
  });

  final String snapUrl;

  final int paymentId;

  final AppRepositories repos;

  @override
  State<_SnapWebviewScreen> createState() => _SnapWebviewScreenState();
}

class _SnapWebviewScreenState extends State<_SnapWebviewScreen> {
  late final WebViewController _webViewController;

  Timer? _timer;

  bool _settled = false;

  @override
  void initState() {
    super.initState();
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadRequest(Uri.parse(widget.snapUrl));

    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _poll() async {
    if (_settled || !mounted) return;
    try {
      final payment = await widget.repos.payments.status(widget.paymentId);
      if (!mounted || _settled) return;
      if (payment.isTerminal) {
        _settled = true;
        _timer?.cancel();
        Navigator.of(context).pop(payment);
      }
    } catch (_) {
      // Polling failures are non-fatal; retry on the next tick.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pembayaran Midtrans'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppTheme.spaceLG),
            child: Center(
              child: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: AppTheme.spaceSM),
                  Text('Menunggu…', style: AppText.caption),
                ],
              ),
            ),
          ),
        ],
      ),
      body: WebViewWidget(controller: _webViewController),
    );
  }
}
