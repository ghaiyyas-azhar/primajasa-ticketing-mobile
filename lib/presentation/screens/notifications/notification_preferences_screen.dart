import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api_client.dart';
import '../../../core/theme.dart';
import '../../../data/repositories/notification_repository.dart';

class NotificationPreferencesScreen extends StatefulWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  State<NotificationPreferencesScreen> createState() => _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState extends State<NotificationPreferencesScreen> {
  late final NotificationRepository _repository;
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _repository = NotificationRepository(context.read<ApiClient>());
    _future = _repository.getPreferences();
  }

  Future<void> _update(Map<String, dynamic> values) async {
    setState(() {});
    try {
      await _repository.updatePreferences(values);
      if (!mounted) return;
      setState(() {
        _future = _repository.getPreferences();
      });
    } catch (_) {
      // ignore error
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Preferensi Notifikasi')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          final prefs = snapshot.data ?? {};
          final booking = prefs['booking_notifications'] as bool? ?? true;
          final payment = prefs['payment_notifications'] as bool? ?? true;
          final departure = prefs['departure_reminders'] as bool? ?? true;
          final schedule = prefs['schedule_change_notifications'] as bool? ?? true;
          final cancellation = prefs['cancellation_notifications'] as bool? ?? true;
          final general = prefs['general_notifications'] as bool? ?? true;

          return ListView(
            padding: const EdgeInsets.all(AppTheme.spaceMD),
            children: [
              _preferenceTile(
                title: 'Notifikasi Pemesanan',
                value: booking,
                onChanged: (v) => _update({
                  'booking_notifications': v,
                  'payment_notifications': payment,
                  'departure_reminders': departure,
                  'schedule_change_notifications': schedule,
                  'cancellation_notifications': cancellation,
                  'general_notifications': general,
                }),
              ),
              _preferenceTile(
                title: 'Notifikasi Pembayaran',
                value: payment,
                onChanged: (v) => _update({
                  'booking_notifications': booking,
                  'payment_notifications': v,
                  'departure_reminders': departure,
                  'schedule_change_notifications': schedule,
                  'cancellation_notifications': cancellation,
                  'general_notifications': general,
                }),
              ),
              _preferenceTile(
                title: 'Pengingat Keberangkatan',
                value: departure,
                onChanged: (v) => _update({
                  'booking_notifications': booking,
                  'payment_notifications': payment,
                  'departure_reminders': v,
                  'schedule_change_notifications': schedule,
                  'cancellation_notifications': cancellation,
                  'general_notifications': general,
                }),
              ),
              _preferenceTile(
                title: 'Perubahan Jadwal',
                value: schedule,
                onChanged: (v) => _update({
                  'booking_notifications': booking,
                  'payment_notifications': payment,
                  'departure_reminders': departure,
                  'schedule_change_notifications': v,
                  'cancellation_notifications': cancellation,
                  'general_notifications': general,
                }),
              ),
              _preferenceTile(
                title: 'Notifikasi Pembatalan',
                value: cancellation,
                onChanged: (v) => _update({
                  'booking_notifications': booking,
                  'payment_notifications': payment,
                  'departure_reminders': departure,
                  'schedule_change_notifications': schedule,
                  'cancellation_notifications': v,
                  'general_notifications': general,
                }),
              ),
              _preferenceTile(
                title: 'Pengumuman Umum',
                value: general,
                onChanged: (v) => _update({
                  'booking_notifications': booking,
                  'payment_notifications': payment,
                  'departure_reminders': departure,
                  'schedule_change_notifications': schedule,
                  'cancellation_notifications': cancellation,
                  'general_notifications': v,
                }),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _preferenceTile({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ListTile(
      title: Text(title),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}