import 'dart:io' show Platform;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:saver_gallery/saver_gallery.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app.dart';
import '../../../core/theme.dart';
import '../../../data/repositories/ticket_repository.dart';
import '../../widgets/async_view.dart';

/// Full-screen QR ticket (`GET /tickets/{booking}/qr`), rendered client-side.
class QrTicketScreen extends StatefulWidget {
  const QrTicketScreen({super.key, required this.bookingId});

  final int bookingId;

  @override
  State<QrTicketScreen> createState() => _QrTicketScreenState();
}

class _QrTicketScreenState extends State<QrTicketScreen> {
  final GlobalKey _captureKey = GlobalKey();

  bool _busy = false;

  Future<Uint8List?> _capturePng() async {
    final boundary = _captureKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return byteData?.buffer.asUint8List();
  }

  String _ticketFileName() =>
      'primajasa_tiket_${DateTime.now().millisecondsSinceEpoch}.png';

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveToGallery() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // WRITE_EXTERNAL_STORAGE only applies below Android 10 (API 29);
      // saver_gallery writes through MediaStore on newer versions.
      if (Platform.isAndroid) {
        await Permission.storage.request();
      }
      final bytes = await _capturePng();
      if (bytes == null) {
        _snack('Gagal menangkap gambar tiket.');
        return;
      }
      final result = await SaverGallery.saveImage(
        bytes,
        fileName: _ticketFileName(),
        androidRelativePath: 'Pictures/Primajasa',
        skipIfExists: false,
      );
      _snack(result.isSuccess
          ? 'Tiket berhasil disimpan ke galeri.'
          : 'Gagal menyimpan tiket: ${result.errorMessage ?? ''}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareTicket() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _capturePng();
      if (bytes == null) {
        _snack('Gagal menangkap gambar tiket.');
        return;
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'image/png')],
          fileNameOverrides: [_ticketFileName()],
          text: 'Tiket bus Primajasa saya.',
        ),
      );
    } catch (e) {
      _snack('Gagal membagikan tiket.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repos = context.read<AppRepositories>();
    return Scaffold(
      backgroundColor: AppTheme.primary,
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        title: const Text('QR Tiket'),
      ),
      body: AsyncView<TicketQr>(
        future: repos.tickets.qr(widget.bookingId),
        onRetry: () => repos.tickets.qr(widget.bookingId),
        builder: (context, qr) {
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppTheme.spaceXXL),
              child: RepaintBoundary(
                key: _captureKey,
                child: Container(
                  color: AppTheme.primary,
                  padding: const EdgeInsets.all(AppTheme.spaceLG),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.directions_bus_rounded,
                        size: 36,
                        color: Colors.white,
                      ),
                      const SizedBox(height: AppTheme.spaceXS),
                      const Text(
                        'PRIMAJASA',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 3,
                        ),
                      ),
                      const SizedBox(height: AppTheme.spaceXXL),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusXL),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                vertical: AppTheme.spaceLG,
                              ),
                              decoration: const BoxDecoration(
                                color: AppTheme.primary,
                                borderRadius: BorderRadius.only(
                                  topLeft:
                                      Radius.circular(AppTheme.radiusXL),
                                  topRight:
                                      Radius.circular(AppTheme.radiusXL),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    qr.bookingCode,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppTheme.spaceXXL),
                            QrImageView(
                              data: qr.qrCode,
                              version: QrVersions.auto,
                              size: 220,
                              backgroundColor: Colors.white,
                              eyeStyle: const QrEyeStyle(
                                eyeShape: QrEyeShape.square,
                                color: AppTheme.primary,
                              ),
                              dataModuleStyle: const QrDataModuleStyle(
                                dataModuleShape: QrDataModuleShape.square,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: AppTheme.spaceLG),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppTheme.spaceXXL,
                              ),
                              child: Text(
                                qr.qrCode,
                                style: AppText.caption.copyWith(
                                  letterSpacing: 2,
                                  color: AppTheme.textSecondary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SizedBox(height: AppTheme.spaceXXL),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTheme.spaceXXL),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTheme.spaceXXL,
                          vertical: AppTheme.spaceMD,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusFull),
                        ),
                        child: const Text(
                          'Tunjukkan QR ini kepada petugas saat naik bus.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: AppTheme.spaceXXL),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : _saveToGallery,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white),
                                minimumSize: const Size(0, 48),
                              ),
                              icon: _busy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.download_rounded),
                              label: const Text('Simpan'),
                            ),
                          ),
                          const SizedBox(width: AppTheme.spaceMD),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _busy ? null : _shareTicket,
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppTheme.primary,
                                minimumSize: const Size(0, 48),
                              ),
                              icon: const Icon(Icons.share_rounded),
                              label: const Text('Bagikan'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
