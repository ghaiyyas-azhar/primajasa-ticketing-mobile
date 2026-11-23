# Primajasa Mobile Ticketing App

Flutter customer app + Laravel REST API backend for PT. Primajasa Perdanarayautama
bus ticketing. Dokumen konsep: `D:\Yas\professional\Konsep_Mobile_Tiketing_Primajasa_v3.0.docx`.

## Stack

- Flutter (Dart) — mobile customer app
- Laravel 12 — REST API + Filament admin panel
- MySQL — database

## Fitur Customer (Flutter)

- Auth: login, register, forgot/reset password, verifikasi email
- Pencarian jadwal (asal, tujuan, tanggal, jumlah penumpang, swap, sort)
- Seat map interaktif + booking + voucher
- Pembayaran Midtrans (Snap WebView)
- QR e-ticket + history booking + detail
- Profil (edit, ganti password, poin loyalitas)
- Notifikasi in-app + preferences
- FAQ, Contact, About, Privacy Policy, Terms
- Simpan & bagikan tiket (download QR ke galeri)
- Onboarding (sekali tampil)
- Push notification (FCM) — wiring siap, butuh google-services.json

## Run

### Backend (Laravel)
```bash
cd ../primajasa_ticketing
cp .env.example .env
composer install
php artisan key:generate
php artisan migrate --seed
php artisan serve --host=0.0.0.0 --port=8000
```

### Flutter
```bash
flutter pub get
flutter run --dart-define=APP_BACKEND_URL=http://192.168.100.10:8000
```

### Build release APK
```bash
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

## Status

Fase 1-2 (core booking flow) selesai. Fase 3 (FCM) scaffolding siap,
menunggu google-services.json. Fase 4 (Loyalty points, rating) selesai.
Reschedule & Refund (UI) dihold per arahan perusahaan.
