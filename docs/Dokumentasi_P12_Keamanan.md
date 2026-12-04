# Dokumentasi Pertemuan 12 — Keamanan Data di Perangkat (RutinKu)

Branch: `v1.0_dev` · Versi: `1.3.0-dev.2+11`

## 01 · Identifikasi Risiko

**Kategori:** penyimpanan sensitif.

**Risiko:** token login Supabase dan data pribadi tersimpan tanpa enkripsi, lalu ikut tersalin oleh backup Android.

| Aspek | Penjelasan |
| --- | --- |
| **Fitur** | Login (Supabase Auth): `supabase_flutter` menyimpan sesi di SharedPreferences dengan kunci `sb-vlwkzlbyxnxqnflbjuap-auth-token` sebagai teks biasa. Rutinitas, check-in, catatan mood (`rutinku_habits`), foto momen, dan log aplikasi juga disimpan di penyimpanan aplikasi. |
| **Pemicu** | `AndroidManifest.xml` tidak mengatur `android:allowBackup` maupun aturan backup, sehingga default Android (backup aktif) berlaku: data aplikasi ikut Auto Backup ke Google Drive dan pindah data ke HP baru. Di HP yang di-root, file juga bisa dibaca langsung karena tidak dienkripsi. |
| **Data / akses yang terpapar** | *Access token* dan *refresh token* (siapa pun yang memegangnya bisa masuk sebagai pemilik akun tanpa password, lalu membaca/menimpa tabel `user_data` dan `users`), email, nama dan nomor telepon, riwayat kebiasaan, catatan mood, foto momen, log. |

## 02 · Perbaikan

1. **Sesi login dienkripsi.** Kelas baru `SecureSessionStorage` (`lib/services/secure_session_storage.dart`) dipasang sebagai `localStorage` Supabase di `main.dart`. Sesi disimpan lewat `flutter_secure_storage`, yang mengenkripsinya dengan kunci dari Android Keystore.
   - Sesi lama di SharedPreferences dipindahkan otomatis lalu dihapus, jadi pengguna tidak perlu login ulang.
   - Jika Keystore gagal, sesi tidak disimpan (pengguna login lagi); tidak ada fallback ke teks biasa. Token tidak pernah dicatat ke log.
2. **Backup Android dimatikan.** `AndroidManifest.xml`: `android:allowBackup="false"`, `android:fullBackupContent="false"`, dan `android:dataExtractionRules="@xml/data_extraction_rules"`. File `res/xml/data_extraction_rules.xml` mengecualikan semua data dari *cloud backup* dan *device transfer* (Android 12+). Data tetap bisa dipulihkan lewat login + Cloud Sync.
3. **Tes regresi:** `test/secure_storage_test.dart` (10 tes) — token tidak tertulis ke SharedPreferences, migrasi sesi lama, logout menghapus sesi, Keystore gagal tidak jatuh ke teks biasa, dan manifest tetap menolak backup.

## 03 · Bukti Hasil

### A. Pengujian otomatis

| Perintah | Hasil |
| --- | --- |
| `flutter pub get` | `flutter_secure_storage 10.3.4` terpasang |
| `flutter analyze` | `No issues found!` |
| `flutter test` | `00:26 +283: All tests passed!` (termasuk 10 tes baru di `secure_storage_test.dart`) |
| GitHub Actions (push `v1.0_dev`, commit `4c31c19`) | Run **#35** *Success* (5m 45s): Analyze & Test, Build APK, Deploy Live (dev-latest) hijau; ringkasan **283 total, 283 passed, 0 failed** |

### B. Pengujian di HP (sebelum vs sesudah)

HP uji: Android (serial `RRGYA00ZE0X`), dihubungkan lewat `adb`.

| Pemeriksaan | Sebelum (APK dev-latest lama) | Sesudah (APK baru) |
| --- | --- | --- |
| `adb shell dumpsys package com.example.rutinku_flutter` → `pkgFlags` | `[ HAS_CODE ALLOW_CLEAR_USER_DATA ALLOW_BACKUP KILL_AFTER_RESTORE ]` — **`ALLOW_BACKUP` aktif**: Android boleh mem-backup data aplikasi | `[ DEBUGGABLE HAS_CODE ALLOW_CLEAR_USER_DATA ]` — **`ALLOW_BACKUP` hilang** (build debug 1.3.0-dev.2+11; `DEBUGGABLE` muncul karena build debug) |
| Isi SharedPreferences (build debug, `run-as`) | [isi: ada `sb-…-auth-token` berisi token teks biasa] | `Select-String "auth-token"` pada `FlutterSharedPreferences.xml` **tidak menemukan apa pun**; sesi berada di `FlutterSecureStorage.xml` (terenkripsi, dikelola `FlutterSecureKeyStorage.xml` + Android Keystore) |
| Isi `FlutterSecureStorage.xml` (`run-as … cat`) | – | Kunci `…_sb-vlwkzlbyxnxqnflbjuap-auth-token` hanya berisi **ciphertext Base64** (bukan JSON token). Kuncinya disimpan sebagai keyset Tink terbungkus Keystore: `AesSivKey` untuk nama kunci dan `AesGcmKey` untuk nilai, sehingga tanpa Android Keystore di HP ini isinya tidak bisa dibaca. |
| Setelah update, pengguna tetap login | – | [isi] |

Catatan: `adb shell bmgr backupnow com.example.rutinku_flutter` sudah menjawab *"Backup is not allowed"* pada versi lama, karena backup lewat `adb` dibatasi oleh sistem/transport backup di HP ini. Perintah itu tidak membedakan sebelum dan sesudah, sehingga bukti yang dipakai adalah flag `ALLOW_BACKUP` dari `dumpsys`, yang langsung mencerminkan isi manifest.
