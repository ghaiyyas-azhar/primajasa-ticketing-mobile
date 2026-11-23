import 'package:flutter/material.dart';

import '../../../core/theme.dart';

/// Static legal document screen — reused for Privacy Policy (CONTENT-04)
/// and Terms & Conditions (CONTENT-05).
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.title, required this.sections});

  final String title;

  final List<LegalSection> sections;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        children: [
          for (final section in sections) ...[
            Text(section.heading, style: AppText.title),
            const SizedBox(height: AppTheme.spaceSM),
            Text(section.body, style: AppText.bodyMedium),
            const SizedBox(height: AppTheme.spaceXL),
          ],
        ],
      ),
    );
  }
}

class LegalSection {
  const LegalSection(this.heading, this.body);

  final String heading;
  final String body;
}

const privacySections = <LegalSection>[
  LegalSection(
    'Pengumpulan Data',
    'Kami mengumpulkan data yang Anda berikan saat mendaftar dan memesan '
    'tiket: nama, email, nomor telepon, serta data penumpang. Data ini '
    'diperlukan untuk memproses pemesanan dan menghubungi Anda terkait '
    'perjalanan.',
  ),
  LegalSection(
    'Penggunaan Data',
    'Data Anda digunakan untuk memproses pembayaran, mengirim e-ticket, '
    'memberitahu perubahan jadwal, dan meningkatkan kualitas layanan. '
    'Kami tidak menjual data pribadi Anda kepada pihak ketiga.',
  ),
  LegalSection(
    'Keamanan Data',
    'Data disimpan pada infrastruktur yang terlindungi dan komunikasi '
    'dienkripsi menggunakan HTTPS. Kata sandi disimpan dalam bentuk '
    'ter-hash.',
  ),
  LegalSection(
    'Hak Pengguna',
    'Anda dapat memperbarui data profil, meminta penghapusan akun, atau '
    'menanyakan data yang kami simpan melalui layanan pelanggan kami.',
  ),
];

const termsSections = <LegalSection>[
  LegalSection(
    'Akun Pengguna',
    'Anda bertanggung jawab atas keamanan akun dan informasi yang '
    'diberikan. Satu akun digunakan oleh satu orang untuk pemesanan '
    'pribadi.',
  ),
  LegalSection(
    'Pemesanan & Pembayaran',
    'Tiket dianggap terkonfirmasi setelah pembayaran berhasil. Harga '
    'berlaku sesuai yang ditampilkan saat pemesanan. Kursi yang tidak '
    'dibayar dalam waktu yang ditentukan akan dibatalkan otomatis.',
  ),
  LegalSection(
    'Kebijakan Perubahan Jadwal',
    'Perubahan jadwal dan pembatalan mengikuti kebijakan operasional '
    'Primajasa. Informasi perubahan akan dikirimkan melalui email atau '
    'notifikasi aplikasi.',
  ),
  LegalSection(
    'Tanggung Jawab',
    'Penumpang diwajibkan hadir tepat waktu di pool keberangkatan dan '
    'menunjukkan QR tiket yang valid. Keterlambatan penumpang bukan '
    'tanggung jawab Primajasa.',
  ),
];
