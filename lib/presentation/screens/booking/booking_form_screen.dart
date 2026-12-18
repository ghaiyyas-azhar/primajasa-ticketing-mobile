import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/api_client.dart';
import '../../../core/formatters.dart';
import '../../../core/theme.dart';
import '../../../data/models/seat.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../services/auth_controller.dart';
import '../../widgets/status_pill.dart';

/// Booking form: one passenger per selected seat + optional voucher, then
/// `POST /bookings`.
class BookingFormScreen extends StatefulWidget {
  const BookingFormScreen({super.key, required this.draft});

  final BookingDraft draft;

  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final Map<int, TextEditingController> _nameControllers = {};

  final Map<int, TextEditingController> _emailControllers = {};

  final Map<int, TextEditingController> _phoneControllers = {};

  final _voucherController = TextEditingController();

  BookingDraft _draft = BookingDraft.empty;

  bool _validatingVoucher = false;

  String? _voucherMessage;

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.draft;
    for (final seat in _draft.selectedSeats) {
      _nameControllers[seat.seatId] = TextEditingController();
      _emailControllers[seat.seatId] = TextEditingController();
      _phoneControllers[seat.seatId] = TextEditingController();
    }
  }

  void _useMyData() {
    final user = context.read<AuthController>().user;
    if (user == null) return;
    for (final seat in _draft.selectedSeats) {
      _nameControllers[seat.seatId]!.text = user.name;
      _emailControllers[seat.seatId]!.text = user.email;
      _phoneControllers[seat.seatId]!.text = user.phone;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Data pengguna berhasil diisi.'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  @override
  void dispose() {
    for (final controller in _nameControllers.values) {
      controller.dispose();
    }
    for (final controller in _emailControllers.values) {
      controller.dispose();
    }
    for (final controller in _phoneControllers.values) {
      controller.dispose();
    }
    _voucherController.dispose();
    super.dispose();
  }

  Future<void> _validateVoucher() async {
    final code = _voucherController.text.trim();
    if (code.isEmpty) return;

    setState(() {
      _validatingVoucher = true;
      _voucherMessage = null;
    });
    final repos = context.read<AppRepositories>();
    try {
      final result = await repos.vouchers.validate(code, _draft.subtotal);
      if (!mounted) return;
      setState(() {
        _draft = _draft.copyWith(
          voucherId: result.voucher.voucherId,
          voucherCode: result.voucher.code,
          discount: result.discount,
        );
        _voucherMessage =
            'Voucher berlaku: potongan ${Fmt.idr(result.discount)}';
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _draft = _draft.copyWith(voucherId: null, voucherCode: null, discount: 0);
        _voucherMessage = e.message;
      });
    } finally {
      if (mounted) setState(() => _validatingVoucher = false);
    }
  }

  Future<void> _submit() async {
    // Re-entry guard: the button is disabled while a request is in flight,
    // but the rebuild that disables it has not necessarily happened yet when
    // a second tap lands, so the flag is checked here as well.
    if (_submitting) return;

    final valid = _formKey.currentState!.validate();
    if (!valid) return;

    final passengers = <PassengerDraft>[];
    for (final seat in _draft.selectedSeats) {
      passengers.add(
        PassengerDraft(
          seatId: seat.seatId,
          fullName: _nameControllers[seat.seatId]!.text.trim(),
          email: _emailControllers[seat.seatId]!.text.trim(),
          phone: _phoneControllers[seat.seatId]!.text.trim(),
        ),
      );
    }

    setState(() => _submitting = true);
    final repos = context.read<AppRepositories>();
    try {
      final booking = await repos.bookings.create(
        scheduleId: _draft.schedule.scheduleId,
        voucherId: _draft.voucherId,
        passengers: passengers,
      );
      if (!mounted) return;
      context.pushReplacementNamed(
        Routes.payment,
        pathParameters: {'id': '${booking.bookingId}'},
        extra: booking,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_submitErrorMessage(e))),
      );
      // The seats this form was built on are no longer held, so the form
      // cannot be submitted again; return to the map, which reloads the
      // authoritative seat state when this route is popped.
      if (e.isConflict) {
        context.pop();
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// Specific message for a failed submit. A validation failure carries the
  /// real reason in `errors`, not in the envelope's generic message.
  String _submitErrorMessage(ApiException e) {
    if (e.isConflict) {
      return '${e.message} Silakan pilih kursi kembali.';
    }

    if (e.isRateLimited) {
      return 'Terlalu banyak permintaan. Tunggu sebentar lalu coba lagi.';
    }

    if (e.isValidation && e.fieldErrors.isNotEmpty) {
      return e.fieldErrors.values.first.first;
    }

    return e.message;
  }

  @override
  Widget build(BuildContext context) {
    if (_draft.selectedSeats.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pemesanan')),
        body: const Center(
          child: Text('Tidak ada kursi yang dipilih.', style: AppText.subtitle),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Data Penumpang')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppTheme.spaceLG),
          children: [
            _SummaryCard(draft: _draft),
            const SizedBox(height: AppTheme.spaceLG),
            _VoucherSection(
              controller: _voucherController,
              validating: _validatingVoucher,
              message: _voucherMessage,
              appliedCode: _draft.voucherCode,
              onValidate: _validateVoucher,
              onRemove: () {
                _voucherController.clear();
                setState(() {
                  _draft = _draft.copyWith(
                    voucherId: null,
                    voucherCode: null,
                    discount: 0,
                  );
                  _voucherMessage = null;
                });
              },
            ),
            const SizedBox(height: AppTheme.spaceLG),
            _UseMyDataButton(
              onPressed: _useMyData,
            ),
            const SizedBox(height: AppTheme.spaceLG),
            for (var i = 0; i < _draft.selectedSeats.length; i++) ...[
              _PassengerCard(
                index: i,
                seat: _draft.selectedSeats[i],
                nameController:
                    _nameControllers[_draft.selectedSeats[i].seatId]!,
                emailController:
                    _emailControllers[_draft.selectedSeats[i].seatId]!,
                phoneController:
                    _phoneControllers[_draft.selectedSeats[i].seatId]!,
              ),
              if (i < _draft.selectedSeats.length - 1)
                const SizedBox(height: AppTheme.spaceMD),
            ],
            const SizedBox(height: AppTheme.spaceSM),
            Text(
              'Pastikan data penumpang sesuai dengan identitas penumpang.',
              style: AppText.caption,
            ),
            const SizedBox(height: AppTheme.spaceXXL),
            _SubmitBar(
              total: _draft.total,
              subtotal: _draft.subtotal,
              discount: _draft.discount,
              submitting: _submitting,
              onSubmit: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.draft});

  final BookingDraft draft;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${draft.schedule.originLabel} → ${draft.schedule.destinationLabel}',
              style: AppText.title,
            ),
            const SizedBox(height: AppTheme.spaceXS),
            Text(
              Fmt.dateTime(draft.schedule.departureTime),
              style: AppText.subtitle,
            ),
            const Divider(height: AppTheme.spaceXXL),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Kursi dipilih', style: AppText.body),
                Text(
                  draft.selectedSeats.map((s) => s.seatNumber).join(', '),
                  style: AppText.bodyMedium,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VoucherSection extends StatelessWidget {
  const _VoucherSection({
    required this.controller,
    required this.validating,
    required this.message,
    required this.appliedCode,
    required this.onValidate,
    required this.onRemove,
  });

  final TextEditingController controller;

  final bool validating;

  final String? message;

  final String? appliedCode;

  final VoidCallback onValidate;

  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final hasApplied = appliedCode != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Kode Voucher', style: AppText.title),
            const SizedBox(height: AppTheme.spaceMD),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    enabled: !hasApplied,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      hintText: 'Masukkan kode voucher',
                      prefixIcon: Icon(Icons.confirmation_number_outlined),
                    ),
                  ),
                ),
                const SizedBox(width: AppTheme.spaceMD),
                if (hasApplied)
                  IconButton.filledTonal(
                    onPressed: onRemove,
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Hapus voucher',
                  )
                else
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: validating ? null : onValidate,
                      child: validating
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Gunakan'),
                    ),
                  ),
              ],
            ),
            if (message != null) ...[
              const SizedBox(height: AppTheme.spaceSM),
              Text(
                message!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: hasApplied
                      ? const Color(0xFF047857)
                      : AppTheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PassengerCard extends StatelessWidget {
  const _PassengerCard({
    required this.index,
    required this.seat,
    required this.nameController,
    required this.emailController,
    required this.phoneController,
  });

  final int index;

  final Seat seat;

  final TextEditingController nameController;

  final TextEditingController emailController;

  final TextEditingController phoneController;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Penumpang ${index + 1}', style: AppText.title),
                const Spacer(),
                StatusPill(
                  label: 'Kursi ${seat.seatNumber}',
                  color: AppTheme.primary,
                  backgroundColor: AppTheme.primaryLight,
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceLG),
            TextFormField(
              controller: nameController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Nama Lengkap',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              validator: (value) {
                final name = value?.trim() ?? '';
                if (name.isEmpty) return 'Nama wajib diisi.';
                if (name.length < 3) return 'Nama minimal 3 karakter.';
                return null;
              },
            ),
            const SizedBox(height: AppTheme.spaceMD),
            TextFormField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
              validator: (value) {
                final email = value?.trim() ?? '';
                if (email.isEmpty) return 'Email wajib diisi.';
                if (!email.contains('@')) return 'Format email tidak valid.';
                return null;
              },
            ),
            const SizedBox(height: AppTheme.spaceMD),
            TextFormField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'No. HP',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: (value) {
                final phone = value?.trim() ?? '';
                if (phone.isEmpty) return 'Nomor telepon wajib diisi.';
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SubmitBar extends StatelessWidget {
  const _SubmitBar({
    required this.total,
    required this.subtotal,
    required this.discount,
    required this.submitting,
    required this.onSubmit,
  });

  final double total;

  final double subtotal;

  final double discount;

  final bool submitting;

  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          children: [
            _PriceRow(label: 'Subtotal', value: subtotal),
            if (discount > 0)
              _PriceRow(label: 'Diskon voucher', value: -discount),
            const Divider(height: AppTheme.spaceXL),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total', style: AppText.title),
                Text(
                  Fmt.idr(total),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceLG),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: submitting ? null : onSubmit,
                child: submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text('Bayar Sekarang'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.label, required this.value});

  final String label;

  final double value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceXS),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppText.body),
          Text(
            value < 0 ? '-${Fmt.idr(-value)}' : Fmt.idr(value),
            style: AppText.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _UseMyDataButton extends StatelessWidget {
  const _UseMyDataButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.person_add_outlined, size: 20),
        label: const Text('Gunakan Data Saya'),
      ),
    );
  }
}
