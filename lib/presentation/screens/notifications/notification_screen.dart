import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api_client.dart';
import '../../../core/theme.dart';
import '../../../data/models/notification.dart' as model;
import '../../../data/repositories/notification_repository.dart';
import '../../widgets/async_view.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  late final NotificationRepository _repository;
  late Future<List<model.Notification>> _future;

  @override
  void initState() {
    super.initState();
    _repository = NotificationRepository(context.read<ApiClient>());
    _future = _repository.getAll();
  }

  void _retry() {
    setState(() {
      _future = _repository.getAll();
    });
  }

  Future<void> _markAllAsRead() async {
    try {
      await _repository.markAllAsRead();
      if (!mounted) return;
      setState(() {
        _future = _repository.getAll();
      });
    } catch (_) {
      // ignore error
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          IconButton(
            icon: const Icon(Icons.mark_email_read),
            onPressed: _markAllAsRead,
          ),
        ],
      ),
      body: AsyncView<List<model.Notification>>(
        future: _future,
        onRetry: _retry,
        builder: (context, notifications) {
          if (notifications.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_off_outlined, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: AppTheme.spaceMD),
                  Text('Belum ada notifikasi', style: AppText.subtitle.copyWith(color: Colors.grey)),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(AppTheme.spaceMD),
            itemCount: notifications.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final notification = notifications[index];
              return ListTile(
                leading: Icon(Icons.notifications, color: notification.isRead ? AppTheme.textSecondary : AppTheme.primary),
                title: Text(notification.title, style: AppText.title),
                subtitle: Text(notification.message, style: AppText.subtitle),
                trailing: notification.isRead
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.mark_email_read),
                        onPressed: () async {
                          try {
                            await _repository.markAsRead(notification.notificationId);
                            if (!mounted) return;
                            setState(() {
                              _future = _repository.getAll();
                            });
                          } catch (_) {
                            // ignore error
                          }
                        },
                      ),
                onTap: () async {
                  try {
                    await _repository.markAsRead(notification.notificationId);
                    if (!mounted) return;
                    setState(() {
                      _future = _repository.getAll();
                    });
                  } catch (_) {
                    // ignore error
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}
