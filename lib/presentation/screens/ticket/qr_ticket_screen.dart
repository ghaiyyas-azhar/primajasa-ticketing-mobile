import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app.dart';
import '../../../core/theme.dart';
import '../../../data/repositories/ticket_repository.dart';
import '../../widgets/async_view.dart';

/// Full-screen QR ticket (`GET /tickets/{booking}/qr`), rendered client-side.
class QrTicketScreen extends StatelessWidget {
  const QrTicketScreen({super.key, required this.bookingId});

  final int bookingId;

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
        future: repos.tickets.qr(bookingId),
        onRetry: () => repos.tickets.qr(bookingId),
        builder: (context, qr) {
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppTheme.spaceXXL),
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
                      borderRadius: BorderRadius.circular(AppTheme.radiusXL),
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
                              topLeft: Radius.circular(AppTheme.radiusXL),
                              topRight: Radius.circular(AppTheme.radiusXL),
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
                      borderRadius: BorderRadius.circular(AppTheme.radiusFull),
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
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
