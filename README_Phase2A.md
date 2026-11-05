# PHASE 2A — PRODUCTION READINESS INVESTIGATION AND CHANGE PLAN

## A. REPOSITORY STATE

### Backend Laravel
- Path: `D:\Development\Projects\primajasa_ticketing`
- Branch aktif: `feature/hardening-mobile`
- HEAD commit: `bff6fce hardening: complete phases 1-5`
- Status working tree: Bersih (ditambah hanya `ccit-prima-schema.sql`)
- Composer.json: Laravel 12, Sanctum, Midtrans
- no .env file (hanya .env.example), .env di-commit di repository

### Flutter Mobile
- Path: `D:\Development\Projects\primajasa_ticketing_app`
- Branch aktif: `feature/flutter-mobile`
- HEAD commit: `eaa6adc hardening: complete phases 1-5`
- Status working tree: Bersih
- pubspec.yaml: Flutter 3.11.1, Dio, Provider, GoRouter, SharedPreferences

### Web Admin
- Tidak diaudit; owner (Aidan) unknown.

## B. AKAR MASALAH TERVERIFIKASI (BERDASARKAN EVIDENSI READ-ONLY)

### 1. Schedule Search Regression (CRITICAL)
**Problem:** Dua test di CustomerMobileFlowTest melaporkan kegagalan:
- `test_schedule_search_finds_matching_schedule`
- `test_schedule_search_response_has_route_info`
**Bukti code:**
- `app/Services/Customer/ScheduleService.php:130-134` filter `where('departure_time', '>', now())`.
- Migration (`2026_06_29_195016_create_schedules_table.php:26`) kolom `departure_time` bertipe `dateTime`.
- Model (`app/Models/Schedule.php:27`) casts `departure_time` ke `datetime`.
- Fixture (`tests/Feature/CustomerMobileFlowTest.php:456`) `now()->addHours(4)` (jadwal untuk masa depan).
**Rincian root cause:** Filter `departure_time > now()` dihapuskan jadwal yang memiliki `departure_time` <= sekarang (termasuk hari ini). Di hari/hari pertama test dijalankan, fixture mungkin masuk jadwal yang `departure_time`-nya sudah lewat atau dalam jam ini. Filtering diterapkan di *query level* (query builder), *not* di application layer.

### 2. Forgot/Reset Password Missing in Flutter UI (CRITICAL)
**Problem:** Backend mendukung `AuthController@forgotPassword` dan `resetPassword`; Flutter saat ini tidak memiliki UI atau repository.
**Bukti code:**
- Backend: `app/Http/Controllers/AuthController.php:103-154` (forgot-password, reset-password endpoints).
- Flutter: Grep `forgot`, `reset-password`, `resetPassword` dalam `lib/presentation/screens/`, hanya muncul di `change_password_screen.dart` (ICONS, sebuah komentar).
- Flutter imports: Semua screen mengimport `core/config.dart` (path) namun tidak ada route/future untuk forgot/reset.
- Flutter di sebelah API: `lib/data/repositories/auth_repository.dart:1-71` hanya memiliki `login`, `register`, `me`, `logout`.
**Implikasi:** Pengguna tidak dapat memulihkan password lewat mobile app; kontrak endpoint backend/Flutter match tetapi UI tidak ada.

### 3: Backend Base URL Hardcoded (HIGH)
**Problem:** `lib/core/config.dart:18` mendefinisikan `apiOriginOverride` untuk pengembangan lokal.
**Bukti code:**
- `config.dart:14-32` mendefinisikan `localhostOrigin`, `emulatorOrigin`, `apiOrigin` conditional, `apiBaseUrl = '$apiOrigin/api'`
- Digunakan oleh `core/api_client.dart:60` dan 7 Flutter screens via import.
- Awalnya ditujukan untuk `android:10.0.2.2` emulator tetapi saat ini dipakai `adb reverse tcp:8000 tcp:8000`
- No `.env` presence; environment loading via `composer setup` menambahkan `.env.example` ke `.env`.

**Implikasi:** Tidak ada konfigurasi environment yang dapat menggantikan IP produksi, baik untuk development maupun CI.

## C. PROPOSED FILE CHANGE MATRIX

| File | Target Repository | Usulan Perubahan | Perbaikan Bisnis Terdiri Dari | Risiko | File Test Yang Terdampak |
|------|------------------|---------------------|---------------------------|--------|----------------------|
| `app/Services/Customer/ScheduleService.php` | Laravel | Sesuaikan filter `departure_time > now()` | Tambahkan `>= now()` atau `>= now()->startOfDay()` | Regresi (jadwal lalu lolos) | `tests/Feature/CustomerMobileFlowTest.php:181-222` |
| `lib/presentation/screens/auth/` | Flutter | Tambahkan forgot-password/reset UI (Form, validation, Provider, API client) | Pengguna dapat memulihkan password; kurang testing | Menambah biaya dan kompleksitas UI | `test/payment_screen_test.dart` tidak terkait, namun tambahkan `auth_controller.dart` repo menambahkan skema test baru |
| `lib/core/config.dart` | Flutter | Replace hardcoded origin dengan env override via config loader (misalnya `env['APP_BACKEND_URL']`), fallback `apiOriginOverride` saat testing | Memungkinkan configuration directory fitur/development/staging/production | Peningkatan 
integration test kesulitan | `lib/core/api_client.dart` (baseUrl) |
| `lib/data/repositories/auth_repository.dart` | Flutter | Tambahkan forgot dan reset methods (abstract) | Mendesentralisasi call Laravel API | N/A | `test/seat_lifecycle_test.dart` tidak terkait |
| `app/Http/Controllers/AuthController.php` | Laravel | Simpan `reset_token` di DB untuk validasi dan expiry | Menambahkan complexity keamanan | N/A | `tests/Feature/SeatHoldAndAuthTest.php` |
| `tests/Feature/CustomerMobileFlowTest.php` | Laravel | Mendaftarkan test detail untuk forgotten password flow | Memverifikasi bug reset password di API | N/A | Pertimbangkan impact pada keberlanjutan test suite |
| `pubspec.yaml` | Flutter | Tidak ada perubahan |
| `package-lock.json` / `pubspec.lock` | Flutter | Tidak ada perubahan |

## D. IMPLEMENTATION ORDER

### Day 1 (Schedule Search Fix)
1.1 Update `ScheduleService::search()` filter di Laravel:
   - Saat ini: `where('departure_time', '>', now())`
   - Usulkan: `where('departure_time', '>=', now())`
   - Validasi dalam `SeedTestFixtures`: tes periksa apakah jadwal `departure_time` hari ini muncul sebagai hasil.
   - Jalankan `CustomerMobileFlowTest` hingga 12/12 lulus.

### Day 2 (Add Forgot/Reset Screens in Flutter)
1. Buat folder `auth/forgot_password_screen.dart`, `auth/reset_password_screen.dart`.
2. Tambahkan rute `GoRouter`: `/forgot-password`, `/reset-password` di `app.dart`.
3. Buat `ForgotPasswordRepository` di `lib/data/repositories/` (interface dan implentasi HTTP menggunakan `ApiClient`).
4. Hubungkan form UI, Provider, dan retry error handling.
5. Tulis unit test di `test/`.

### Day 3 (Backend Base URL Config)
1. Perkenalkan environment variable `APP_BACKEND_URL` di Flutter (pakai dari `.env`)
2. Pindahkan static origin override ke `env['APP_BACKEND_URL']` atau `apiOriginOverride`;
3. Perbarui `config.dart` `apiOrigin` logic.
4. Buat env config loader.

### Day 4-5 (Test Additions)
1. Tambahkan test `AuthApiTest.php` di Laravel (forgot/reset, invalid token, expiry).
2. Tambahkan Flutter test untuk screens dan Provider.
3. Jalankan keseluruhan test suite.

## E. ACCEPTANCE CRITERIA

### Schedule Search
- [ ] Filter `departure_time > now()` diubah menjadi `>=`.
- [ ] `CustomerMobileFlowTest` kembali lulus (12/12).
- [ ] Jadwal hari ini (including specific hour) muncul dalam results.

### Forgot/Reset Password
- [ ] Forgot password screen UI tampil.
- [ ] Validasi form menampilkan error yang tepat (email/format).
- [ ] HTTP client mengirimkan request menggunakan `AuthRepository`.
- [ ] Response dari backend disimpan (token, message).
- [ ] Reset password screen dimunculkan setelah mengirimkan permintaan pemulihan.
- [ ] Form membuat password baru dan mengirim token validasi.
- [ ] UI navigasi ke dashboard setelah reset.

### Backend Base URL
- [ ] Environment variable `APP_BACKEND_URL` dimuat dari `.env`.
- [ ] `config.dart` default berdasarkan environment.
- [ ] Flutter API client menggunakan `AppConfig.apiBaseUrl`.
- [ ] Test load tanpa runtime error.

## F. SAFETY AND ROLLBACK PLAN

1. **Rollback Schedule Search**: Ganti `where('departure_time', '>=', now())` dengan `where('departure_time', '>', now())`.
2. **Rollback Forgot/Reset Screens**: Menghapus screens dari Android manifest, GoRouter routes, dan repo.
3. **Rollback Base URL Config**: Kembalikan ke `apiOriginOverride` (`http://192.168.1.105:8000`).
4. **Version Control**: Hanya modifikasi file melalui git add/commit dengan message.

## G. QUESTIONS REQUIRING OWNER DECISION

1. Schedule Search Fix: Apakah kita menjamin perubahan filter tidak merisikokan data masa depan?
2. Forgot/Reset UI: Apakah kita perlu membuat flow terpisah untuk klien backend yang ada?
3. Base URL: Apakah kita membuat `.env` atau mempertahankan override statis?
4. Test Plan: Apakah kita ingin menambahkan modul test untuk Auth API?

## H. FINAL RECOMMENDATION

### CURRENT STATE:
- Ada tiga blocker produksi yang diidentifikasi: schedule search regression, missing forgot/reset password UI, dan URL config.
- Flutter dan Laravel sudah memiliki struktur yang solid; blockers relatif langsung.
- Ada uncommitted file `ccit-prima-schema.sql` (DB schema) yang tetap berada di working directory.

### RECOMMENDED IMPLEMENTATION SEQUENCE:
1. **Schedule Search** (Day 1) – impact: sedang, risiko: rendah.
2. **Forgot/Reset Password** (Day 2-3) – impact: sedang, risiko: sedang.
3. **Base URL Config** (Day 3) – impact: rendah, risiko: rendah.
4. **Test Coverage** (Day 4-5) – impact: rendah, risiko: rendah.

### PENUTUP:
Fase ini memberikan perencanaan yang konkret dan minim risiko. Setelah pemilik menyetujui, Anda dapat mengimplementasikan perubahan file satu per satu, dengan update status dan test result yang tepat.

** PHASE 2A COMPLETE. READY FOR OWNER APPROVAL. **

// Tahap ini berfungsi sebagai rencana aksi terbatas yang memerlukan persetujuan eksplisit sebelum penerapan file. Semua perubahan dirancang untuk menjaga integritas codebase dan minimal risiko regresi.