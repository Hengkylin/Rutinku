# Dokumentasi — Sistem Token & Logout Otomatis (RutinKu)

**Permintaan dosen:** harus ada sistem token, mis. 3 atau 7 hari sekali pengguna logout otomatis.
**Keputusan:** batas sesi **7 hari** sejak login (nilai di satu konstanta, `SessionPolicy.maxAge`; bisa diganti 3 hari).

## 1. Cara kerja token di RutinKu

| Token | Asal | Masa berlaku | Disimpan |
| --- | --- | --- | --- |
| **Access token** (JWT) | Supabase Auth, dikirim di setiap request ke tabel `user_data` / `users` | ±1 jam, diperbarui otomatis | `flutter_secure_storage` (Android Keystore, P12) |
| **Refresh token** | Supabase Auth, dipakai untuk meminta access token baru | Tidak kedaluwarsa sendiri | `flutter_secure_storage` |
| **Batas sesi RutinKu** (baru) | Dicatat aplikasi saat login berhasil (`rutinku_session_started_at`) | **7 hari** | SharedPreferences (hanya waktu, bukan rahasia) |

Tanpa batas tambahan, refresh token membuat pengguna tetap login selamanya. Batas sesi RutinKu memaksa login ulang setelah 7 hari. Saat batas tercapai, `signOut()` menghapus access & refresh token dari perangkat dan mencabut sesi di server.

## 2. Alur

1. **Login berhasil** (`AuthService.login`, juga masuk lewat kode reset password) → `SessionPolicy.markStarted(now)`.
2. **Pemeriksaan** di `MainScreen` (layar utama setelah login):
   - saat aplikasi dibuka;
   - setiap kali aplikasi kembali dari latar belakang (`didChangeAppLifecycleState` → `resumed`);
   - lewat `Timer` yang berbunyi tepat di waktu kedaluwarsa jika aplikasi sedang terbuka.
3. **Kedaluwarsa** (`now ≥ login + 7 hari`) → alurnya sama dengan logout manual:
   - perubahan tertunda dikirim dan data lokal akun disimpan (`prepareLogout`);
   - `AuthService.logout()` menghapus token dan catatan sesi;
   - pengguna dibawa ke halaman **Login** dengan pesan merah *"Sesi login sudah berakhir (7 hari). Silakan login lagi."*
4. **Logout manual** (Cloud Sync → Logout) juga menghapus catatan sesi.
5. **Sesi lama** (login sebelum fitur ini ada, belum punya catatan) mulai dihitung saat pertama kali diperiksa.

## 3. Posisi kode

| File | Isi |
| --- | --- |
| `lib/services/session_policy.dart` | `maxAge` (7 hari), `markStarted`, `startedAt`, `clear`, `isExpired`, `expiresAt`, `expiredMessage` |
| `lib/services/auth_service.dart` | `login` / `verifyRecoveryCode` mencatat awal sesi, `logout` membersihkan |
| `lib/repositories/sync_repository.dart` | `signOut` (logout dari Cloud Sync) membersihkan catatan sesi |
| `lib/screens/main_screen.dart` | `_checkSession`, `_expire`, observer siklus hidup aplikasi, `Timer` |

## 4. Pengujian — `test/session_policy_test.dart` (9 tes)

- Batas 7 hari: belum kedaluwarsa pada 6 hari 23 jam 59 menit, kedaluwarsa tepat pada 7 hari.
- Catatan sesi tersimpan lalu terhapus.
- `AuthService.login` mencatat awal sesi; `AuthService.logout` menghapusnya.
- `MainScreen`:
  - sesi > 7 hari → logout dan pindah ke Login dengan pesan;
  - sesi masih berlaku → tetap di aplikasi;
  - kedaluwarsa saat aplikasi di latar belakang → logout saat dibuka lagi;
  - sesi lama tanpa catatan → mulai dihitung.

| Pemeriksaan | Hasil |
| --- | --- |
| `flutter analyze` | No issues found! |
| `flutter test` | 00:15 +371: All tests passed! |

## 5. Demo di HP (tanpa menunggu 7 hari)

```powershell
flutter run --dart-define=SESSION_MAX_AGE_MINUTES=2
```

1. Login.
2. Tunggu 2 menit dengan aplikasi tetap terbuka, atau tutup lalu buka lagi setelah 2 menit.
3. Aplikasi kembali ke halaman Login dengan pesan *"Sesi login sudah berakhir (2 menit)…"*.

Build biasa (`flutter run` / APK rilis) memakai 7 hari.

### Bukti di HP (17 Desember 2026, `--dart-define=SESSION_MAX_AGE_MINUTES=2`)

![Sesi berakhir](gambar_dokumentasi-sesi/sesi_berakhir.jpg)

Dua menit setelah login, aplikasi otomatis keluar ke halaman **Login** dengan pesan merah *"Sesi login sudah berakhir (2 menit). Silakan login lagi."* Token sudah dihapus: setelah aplikasi ditutup dan dibuka lagi, aplikasi tetap di halaman Login sampai pengguna login ulang.
