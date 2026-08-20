import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/theme.dart';
import '../../../data/models/lokasi.dart';
import '../../../data/repositories/schedule_repository.dart';

/// Modal bottom sheet that searches locations via `GET /locations` and
/// returns the selected [Lokasi] (or null when dismissed).
class LocationPickerSheet {
  LocationPickerSheet._();

  static Future<Lokasi?> show(
    BuildContext context, {
    required String title,
    int? excludeId,
  }) {
    final repo = context.read<AppRepositories>().schedules;
    return showModalBottomSheet<Lokasi>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusXXL),
        ),
      ),
      builder: (_) => _SheetBody(
        repo: repo,
        title: title,
        excludeId: excludeId,
      ),
    );
  }
}

class _SheetBody extends StatefulWidget {
  const _SheetBody({
    required this.repo,
    required this.title,
    this.excludeId,
  });

  final ScheduleRepository repo;

  final String title;

  final int? excludeId;

  @override
  State<_SheetBody> createState() => _SheetBodyState();
}

class _SheetBodyState extends State<_SheetBody> {
  final _searchController = TextEditingController();

  List<Lokasi>? _items;

  Object? _error;

  String _query = '';

  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _items = null;
    });
    try {
      final page = await widget.repo.locations(
        search: _query.isEmpty ? null : _query,
        perPage: 50,
      );
      if (!mounted) return;
      setState(() => _items = page.items);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.75;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            // Drag handle
            const SizedBox(height: AppTheme.spaceMD),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
              ),
            ),
            // Title
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.spaceXL,
                AppTheme.spaceLG,
                AppTheme.spaceLG,
                AppTheme.spaceLG,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(widget.title, style: AppText.titleLarge),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: AppTheme.background,
                      foregroundColor: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            // Search field
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spaceXL,
              ),
              child: TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  hintText: 'Cari lokasi...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (value) {
                  _query = value.trim();
                  _debounce?.cancel();
                  _debounce = Timer(
                    const Duration(milliseconds: 300),
                    () => _load(),
                  );
                },
              ),
            ),
            const SizedBox(height: AppTheme.spaceMD),
            Expanded(child: _buildList()),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceXXXL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 40,
                color: AppTheme.textSecondary,
              ),
              const SizedBox(height: AppTheme.spaceMD),
              Text(
                'Gagal memuat lokasi',
                style: AppText.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppTheme.spaceMD),
              TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final items = _items;
    if (items == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final visible = widget.excludeId == null
        ? items
        : items.where((l) => l.locationId != widget.excludeId).toList();

    if (visible.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.location_off_outlined,
              size: 48,
              color: AppTheme.textSecondary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: AppTheme.spaceMD),
            Text(
              'Lokasi tidak ditemukan',
              style: AppText.subtitle,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: AppTheme.spaceXXL),
      itemCount: visible.length,
      itemBuilder: (context, index) {
        final item = visible[index];
        return ListTile(
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(AppTheme.radiusSM),
            ),
            child: Icon(
              item.locationType.toLowerCase() == 'terminal'
                  ? Icons.directions_bus_filled_rounded
                  : Icons.location_on_outlined,
              color: AppTheme.primary,
              size: 20,
            ),
          ),
          title: Text(
            item.locationName,
            style: AppText.bodyMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: item.subtitle.isEmpty
              ? null
              : Text(
                  item.subtitle,
                  style: AppText.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
          onTap: () => Navigator.of(context).pop(item),
        );
      },
    );
  }
}
