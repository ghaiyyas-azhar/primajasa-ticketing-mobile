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

  bool _loading = true;

  Object? _error;

  @override
  void initState() {
    super.initState();
    _booking = widget.booking;
    _load();
  }

  Future<void> _load() async {
    final repos = context.read<AppRepositories>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final payment = await repos.payments.createForBooking(
        widget.bookingId,
      );
      final booking = _booking ?? await repos.bookings.detail(widget.bookingId);
      if (!mounted) return;
      setState(() {
        _payment = payment;
        _booking = booking;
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
    final payment = _payment;
    if (payment == null || payment.snapToken.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Snap token tidak tersedia. Coba lagi nanti.'),
        ),
      );
      return;
    }

    final repos = context.read<AppRepositories>();
    final result = await Navigator.of(context).push<Payment>(
      MaterialPageRoute(
        builder: (_) => _SnapWebviewScreen(
          snapUrl: AppConfig.snapUrl(payment.snapToken),
          paymentId: payment.paymentId,
          repos: repos,
        ),
      ),
    );

    if (!mounted) return;
    if (result != null && result.isSuccess) {
      context.pushReplacementNamed(
        Routes.ticketDetail,
        pathParameters: {'id': '${widget.bookingId}'},
      );
    } else {
      await _load();
    }
  }

  Future<void> _retry() async {
    final payment = _payment;
    if (payment == null) return;
    final repos = context.read<AppRepositories>();
    try {
      final newPayment = await repos.payments.retry(payment.paymentId);
      if (!mounted) return;
      setState(() => _payment = newPayment);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Snap token berhasil dibuat ulang.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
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
                _error.toString(),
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
    if (payment == null) {
      return const Center(
        child: Text('Data pembayaran tidak tersedia.', style: AppText.subtitle),
      );
    }

    final amount = _booking?.totalPrice ?? payment.amount;
    final isSuccess = payment.isSuccess;
    final isRetryable = payment.isRetryable;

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
                    StatusPill.payment(payment.paymentStatus),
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
        Container(
          padding: const EdgeInsets.all(AppTheme.spaceMD),
          decoration: BoxDecoration(
            color: AppTheme.primaryLight,
            borderRadius: BorderRadius.circular(AppTheme.radiusMD),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppTheme.primary,
              ),
              const SizedBox(width: AppTheme.spaceSM),
              Expanded(
                child: Text(
                  'Pembayaran melalui Midtrans (Virtual Account, QRIS, dan metode '
                  'lainnya). Batas waktu 15 menit.',
                  style: AppText.caption.copyWith(color: AppTheme.primaryDark),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTheme.spaceXXL),
        if (isSuccess)
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: () => context.pushReplacementNamed(
                Routes.ticketDetail,
                pathParameters: {'id': '${widget.bookingId}'},
              ),
              icon: const Icon(Icons.confirmation_number_rounded),
              label: const Text('Lihat Tiket'),
            ),
          )
        else if (isRetryable)
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _openSnap,
              icon: const Icon(Icons.payment_rounded),
              label: Text(
                payment.isFailed ? 'Bayar Ulang' : 'Bayar Sekarang',
              ),
            ),
          )
        else
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _retry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Buat Snap Token Baru'),
            ),
          ),
        if (!isSuccess) ...[
          const SizedBox(height: AppTheme.spaceMD),
          SizedBox(
            height: 52,
            child: OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.sync_rounded),
              label: const Text('Periksa Status Pembayaran'),
            ),
          ),
        ],
      ],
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
/// (success/expired/failed/cancelled/refunded).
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
