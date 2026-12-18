import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';

/// Wraps an async load with loading / error / data states.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.future,
    required this.builder,
    this.onRetry,
    this.loading,
  });

  final Future<T> future;

  final Widget Function(BuildContext context, T data) builder;

  final VoidCallback? onRetry;

  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return loading ?? const _DefaultLoading();
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            onRetry: onRetry,
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return const EmptyView(
            icon: Icons.search_off_rounded,
            title: 'Data tidak ditemukan.',
          );
        }
        return builder(context, data);
      },
    );
  }
}

class _DefaultLoading extends StatelessWidget {
  const _DefaultLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(AppTheme.spaceXXXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: AppTheme.spaceLG),
            Text('Memuat data...', style: AppText.subtitle),
          ],
        ),
      ),
    );
  }
}

/// Renders an [ApiException] (or generic) message with a retry button.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, this.error, this.message, this.onRetry});

  final Object? error;

  final String? message;

  final VoidCallback? onRetry;

  String _resolveMessage() {
    if (message != null) return message!;
    if (error is ApiException) {
      final apiError = error as ApiException;
      if (apiError.isUnauthorized) return 'Sesi telah berakhir. Silakan masuk kembali.';
      if (apiError.isNotFound) return 'Data tidak ditemukan.';
      if (apiError.isForbidden) return 'Anda tidak memiliki akses.';
      final fieldErrors = apiError.fieldErrors.values
          .where((messages) => messages.isNotEmpty)
          .map((messages) => messages.first)
          .toList();
      if (fieldErrors.isNotEmpty) return fieldErrors.first;
      return apiError.message;
    }
    return 'Terjadi kesalahan. Silakan coba lagi.';
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceXXXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppTheme.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                size: 36,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: AppTheme.spaceXL),
            Text(
              _resolveMessage(),
              textAlign: TextAlign.center,
              style: AppText.body,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppTheme.spaceXXL),
              SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  label: const Text('Coba Lagi'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Empty-state placeholder.
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
  });

  final IconData icon;

  final String title;

  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceXXXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppTheme.background,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: AppTheme.spaceXL),
            Text(
              title,
              style: AppText.title,
              textAlign: TextAlign.center,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppTheme.spaceSM),
              Text(
                subtitle!,
                style: AppText.subtitle,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
