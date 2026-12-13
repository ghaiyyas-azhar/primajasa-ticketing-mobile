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
  final List<model.Notification> _items = [];
  int _currentPage = 1;
  int _lastPage = 1;
  bool _loading = false;
  bool _hasMore = true;
  Object? _error;
  Object? _loadMoreError;

  @override
  void initState() {
    super.initState();
    _repository = NotificationRepository(context.read<ApiClient>());
    _loadPage(1);
  }

  Future<void> _loadPage(int page) async {
    if (_loading) return;
    if (page > 1 && !_hasMore) return;
    setState(() {
      _loading = true;
      _loadMoreError = null;
    });
    try {
      final pageData = await _repository.getPage(page: page);
      if (!mounted) return;
      setState(() {
        for (final item in pageData.items) {
          if (!_items.any((e) => e.notificationId == item.notificationId)) {
            _items.add(item);
          }
        }
        _currentPage = page;
        _lastPage = pageData.lastPage == 0 ? page : pageData.lastPage;
        _hasMore = _lastPage > _currentPage;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (page == 1 && _items.isEmpty) {
          _error = e;
        } else {
          _loadMoreError = e;
        }
        _loading = false;
      });
    }
  }

  Future<void> _reload() async {
    setState(() {
      _items.clear();
      _currentPage = 1;
      _lastPage = 1;
      _hasMore = true;
      _error = null;
    });
    await _loadPage(1);
  }

  Future<void> _markAllAsRead() async {
    try {
      await _repository.markAllAsRead();
      if (!mounted) return;
      await _reload();
    } catch (_) {
      // best-effort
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
      body: _loading && _items.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _items.isEmpty
          ? ErrorView(error: _error, onRetry: _reload)
          : _items.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.notifications_off_outlined,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: AppTheme.spaceMD),
                  Text(
                    'Belum ada notifikasi',
                    style: AppText.subtitle.copyWith(color: Colors.grey),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(AppTheme.spaceMD),
              itemCount: _items.length + (_hasMore ? 1 : 0),
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                if (index == _items.length) {
                  if (_loadMoreError != null) {
                    return OutlinedButton(
                      onPressed: () => _loadPage(_currentPage + 1),
                      child: const Text('Coba Lagi'),
                    );
                  }
                  if (_loading) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  return TextButton(
                    onPressed: () => _loadPage(_currentPage + 1),
                    child: const Text('Muat lebih banyak'),
                  );
                }
                final notification = _items[index];
                return ListTile(
                  leading: Icon(
                    Icons.notifications,
                    color: notification.isRead
                        ? AppTheme.textSecondary
                        : AppTheme.primary,
                  ),
                  title: Text(notification.title, style: AppText.title),
                  subtitle: Text(notification.message, style: AppText.subtitle),
                  trailing: notification.isRead
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.mark_email_read),
                          onPressed: () async {
                            try {
                              await _repository.markAsRead(
                                notification.notificationId,
                              );
                              if (!mounted) return;
                              await _reload();
                            } catch (_) {}
                          },
                        ),
                  onTap: () async {
                    try {
                      await _repository.markAsRead(notification.notificationId);
                      if (!mounted) return;
                      await _reload();
                    } catch (_) {}
                  },
                );
              },
            ),
    );
  }
}
