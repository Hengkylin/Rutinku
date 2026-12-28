# HowToRun — RutinKu

## 1. Deskripsi Aplikasi

**RutinKu** adalah aplikasi *habit tracker* berbasis Flutter (fokus Android) untuk membantu pengguna membangun konsistensi kebiasaan harian. Fitur utama:

- **Autentikasi Penuh (Supabase Auth)** — **Login** (`/login`), **Register + Verifikasi Email** (`/register`, menampilkan dialog cek email alih-alih langsung masuk; link verifikasi membuka aplikasi lewat *deep link*), **Lupa Password** (`/forgot-password`, mengirim **kode 6 digit** ke email), **Masukkan Kode** (verifikasi kode OTP, bisa kirim ulang), dan **Password Baru**.
- **Manajemen kebiasaan (CRUD)** — tambah, ubah, hapus (dengan *undo*), serta *habit stacking* dan templat kebiasaan.
- **Check-in harian, mood refleksi, & streak** — tandai kebiasaan selesai, atur mode istirahat/refleksi mood, dan lihat perhitungan *streak* beruntun secara dinamis.
- **Progressive Habit Tracking** — beri target angka harian & satuan (mis. 8 gelas); tambah progres dengan tombol **[+]** sampai target tercapai.
- **Kamera / Visual Habit Journal ("Abadikan Momen")** — ambil foto bukti atau kenangan penyelesaian kebiasaan harian menggunakan kamera perangkat (`image_picker` & `path_provider`) yang disimpan ke penyimpanan aplikasi dan dapat dilihat pada riwayat kalender.
- **Kalender balok 3D & riwayat** — 28 hari terakhir sebagai balok yang bisa diputar di Beranda; halaman Kalender menampilkan check-in, catatan refleksi, dan foto momen per tanggal.
- **Asisten** — rangkuman dan saran rutinitas yang dihitung di perangkat, tanpa internet.
- **Tema terang & gelap** — pilih Sistem, Terang, atau Gelap di tab Milikku.
- **Habit Analytics** — kebiasaan paling konsisten (30 hari), hari yang paling sering terlewat (4 minggu), dan grafik batang komparasi minggu ini vs minggu lalu (`fl_chart`).
- **Profil pengguna** — ubah nama (wajib, minimal 3 karakter) dan nomor telepon (opsional, angka minimal 10 digit); disimpan ke tabel Supabase `users` dan di-cache di perangkat.
- **Penyimpanan lokal** — data kebiasaan disimpan secara persisten di perangkat dengan `SharedPreferences`.
- **Pengingat notifikasi lokal** — notifikasi terjadwal harian sesuai zona waktu lokal pengguna (`flutter_local_notifications` & `timezone`).
- **Supabase Cloud Sync (JSONB)** — pratinjau data cloud (*Fetch*), pencadangan data lokal ke cloud (*Backup* `upsert`), dan pemulihan data cloud ke perangkat (*Restore*) pada tabel PostgreSQL `user_data`, lengkap dengan penanganan *loading*, *empty*, *error*, dan tombol *retry*.

State management: **Riverpod**. Detail arsitektur ada di [ARCHITECTURE.md](ARCHITECTURE.md).

---

## 2. Prasyarat (Prerequisites)

| Kebutuhan | Versi / Keterangan |
|---|---|
| Flutter SDK | Stable, Dart SDK `^3.13.4` (diuji dengan Flutter 3.47.5 / Dart 3.13.4) |
| Android SDK | Android SDK Platform + Build-Tools + Platform-Tools (via Android Studio) |
| Android NDK | **28.2.13676358** (install lewat *SDK Manager → SDK Tools → NDK (Side by side)*) |
| Java (JDK) | **Java 17** (`JAVA_HOME` harus mengarah ke JDK 17) |
| Perangkat | Emulator Android atau perangkat fisik (USB debugging aktif, koneksi internet untuk autentikasi & sinkronisasi Supabase) |

Verifikasi lingkungan:

```bash
flutter doctor -v
java -version
```

---

## 3. Instalasi Dependensi

Seluruh perintah dijalankan dari folder project Flutter:

```bash
cd rutinku_flutter
flutter pub get
```

> Konfigurasi URL dan *publishable key* Supabase telah diinisialisasi di `lib/main.dart`, sehingga aplikasi dapat langsung dijalankan tanpa konfigurasi `.env` tambahan.

> ⚠️ **Wajib di Supabase Dashboard** (sekali per project): template email **Reset password** harus berisi kode `{{ .Token }}`, dan **Site URL** diisi `io.supabase.rutinku://login-callback/`. Langkah lengkap ada di [bagian 5](#5-catatan-konfigurasi-khusus-android) poin 4 dan 6.

---

## 4. Menjalankan Aplikasi & Panduan Alur Singkat

```bash
# Lihat perangkat/emulator yang tersedia
flutter devices

# Jalankan pada perangkat default
flutter run

# Atau pilih perangkat tertentu
flutter run -d <device_id>
```

### Alur Penggunaan Fitur Utama:
1. **Autentikasi (`LoginScreen` / `RegisterScreen` / `ForgotPasswordScreen` / `VerifyResetCodeScreen` / `UpdatePasswordScreen`):**
   - Jika belum masuk (`currentUser == null`), aplikasi otomatis menampilkan halaman **Login**.
   - **Daftar & verifikasi email:** pilih **"Belum punya akun? Daftar"**, isi email, password (minimal 6 karakter), dan konfirmasi password. Setelah berhasil, muncul dialog **"Cek Email Anda"**; tekan **Ke Halaman Login**, buka link verifikasi di email (link membuka aplikasi), lalu login. Jika link sudah kedaluwarsa atau sudah pernah dipakai, muncul SnackBar merah yang menjelaskannya.
   - **Lupa password:** pilih **"Lupa Password?"** di halaman Login, isi email, lalu tekan **Kirim Kode Reset**. SnackBar *"Kode reset telah dikirim ke email Anda"* muncul dan aplikasi pindah ke layar **Masukkan Kode**.
   - **Masukkan kode:** ketik **kode 6 digit** dari email terbaru, lalu tekan **Verifikasi Kode**. Kode salah/kedaluwarsa menampilkan SnackBar merah; tekan **Kirim ulang kode** untuk meminta kode baru (kode lama tidak berlaku lagi).
   - **Password baru:** isi **Password Baru** dan **Konfirmasi Password Baru** (minimal 6 karakter dan harus sama), tekan **Simpan Password**, lalu aplikasi kembali ke Beranda.
2. **Manajemen Kebiasaan & Abadikan Momen (`DashboardScreen`):**
   - Tekan **Tambah** di samping judul "Kebiasaan hari ini" untuk memilih templat kebiasaan atau membuat kebiasaan kustom (beserta jam pengingat opsional).
   - Isi **Target harian** (default 1) dan **Satuan** (opsional, mis. "gelas") untuk kebiasaan progresif. Kebiasaan dengan target > 1 menampilkan progres `n dari target satuan` dan tombol **[+]** di kartunya; popup **"Target tercapai"** muncul sekali saat target terpenuhi (tutup dengan **Lanjutkan**), lalu tombol berganti menjadi centang toska. Target 1 tetap memakai tombol centang biasa.
   - Ketuk kartu kebiasaan (atau tekan lama) untuk membuka menu **Catat Refleksi / Status**, **Edit Kebiasaan**, dan **Hapus Kebiasaan**.
   - Geser kalender balok di atas daftar untuk memutarnya; ketuk satu balok untuk melihat hasil hari itu.
   - Ketuk kartu kebiasaan lalu pilih **Abadikan Momen** untuk menjalankan fitur **Abadikan Momen** (*Visual Habit Journal*) menggunakan kamera perangkat.
3. **Cloud Sync (`SyncScreen`):**
   - Ketuk ikon *cloud sync* di bagian atas Dashboard untuk melihat data di Supabase, melakukan **Backup Data Lokal ke Cloud**, **Restore Cloud ke Perangkat Ini**, atau **Logout**.
4. **Analitik (`AnalyticsScreen`):**
   - Buka tab **Analitik** di navigasi bawah untuk melihat kartu **Paling konsisten** dan **Paling sering terlewat**, serta grafik **Apakah minggu ini membaik?** dengan teks selisih (mis. `+17,9% dari minggu lalu`, hijau jika naik dan merah jika turun).
   - Jika belum ada kebiasaan, halaman menampilkan pesan kosong.
5. **Asisten (`AssistantScreen`):**
   - Buka tab **Asisten**, ketuk salah satu pertanyaan atau ketik sendiri, mis. *"gimana progres lari?"* atau *"beri saran"*.
   - Ketuk sebuah saran untuk membuka form Edit yang sudah terisi, periksa, lalu tekan **Simpan perubahan**.
6. **Profil & Tema (`ProfileScreen`):**
   - Pilih **Sistem**, **Terang**, atau **Gelap** di bagian **Tema**.
   - Buka tab **Milikku** di navigasi bawah, isi **Nama Lengkap** dan **Nomor Telepon (Opsional)**, lalu tekan **Simpan**.
   - Input yang tidak valid langsung ditandai di bawah field; jika penyimpanan gagal, pesan error tampil di SnackBar merah.
7. **Update Aplikasi (`UpdateSheet`):**
   - Saat ada rilis stabil yang lebih baru, lembar "RutinKu x.y.z tersedia" muncul beserta catatan perubahannya. Tekan **Update sekarang** untuk mengunduh, lalu konfirmasi di dialog Android; atau **Nanti** untuk menunda 3 hari.
   - Untuk mengecek sendiri, buka **Milikku → Update Aplikasi**.
8. **Panduan Awal (`OnboardingScreen`):**
   - Muncul sekali saat aplikasi pertama dibuka. Tekan **Lanjut** untuk mengenal fitur dan mengatur preferensi, atau **Lewati**. Bisa dibuka lagi di **Milikku → Panduan Aplikasi**.

> Saat pertama kali dibuka atau saat fitur terkait digunakan, aplikasi meminta izin notifikasi (Android 13+), izin alarm presisi (Android 12+/14+), serta izin kamera ketika mengambil foto momen. Jika izin **ditolak**, aplikasi tetap berjalan normal tanpa *crash*.

---

## 5. Catatan Konfigurasi Khusus Android

Konfigurasi berikut sudah diterapkan di project (tidak perlu diubah manual):

1. **Core library desugaring v2.1.4** — dibutuhkan oleh `flutter_local_notifications`.
   File: `android/app/build.gradle.kts`
   ```kotlin
   compileOptions {
       sourceCompatibility = JavaVersion.VERSION_17
       targetCompatibility = JavaVersion.VERSION_17
       isCoreLibraryDesugaringEnabled = true
   }
   dependencies {
       coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
   }
   ```
2. **`kotlin.incremental=false`** — menghindari error *incremental compilation* Kotlin (mis. konflik path cache lintas drive pada Windows).
   File: `android/gradle.properties`
   ```properties
   kotlin.incremental=false
   ```
3. **Java 17** dipakai untuk `sourceCompatibility`, `targetCompatibility`, dan `jvmTarget` Kotlin.
4. **Deep Link Supabase Auth** (`io.supabase.rutinku://login-callback/`) — agar link **verifikasi pendaftaran** di email membuka aplikasi.
   File: `android/app/src/main/AndroidManifest.xml` (di dalam `<activity>` MainActivity)
   ```xml
   <intent-filter>
       <action android:name="android.intent.action.VIEW"/>
       <category android:name="android.intent.category.DEFAULT"/>
       <category android:name="android.intent.category.BROWSABLE"/>
       <data
           android:scheme="io.supabase.rutinku"
           android:host="login-callback"/>
   </intent-filter>
   ```
   > ⚠️ **Langkah manual wajib:** di **Supabase Dashboard → Authentication → URL Configuration**, isi **Site URL** dengan `io.supabase.rutinku://login-callback/` (disarankan juga menambahkannya di **Redirect URLs**). Link verifikasi pendaftaran diarahkan ke Site URL, sehingga tanpa langkah ini link akan membuka browser, bukan aplikasi. Jika skema diubah, ubah AndroidManifest dan Site URL sekaligus.
5. **Izin `REQUEST_INSTALL_PACKAGES`**: dipakai update dari dalam aplikasi untuk membuka dialog pemasangan Android (`AppUpdater.kt`). Pengguna tetap harus menyalakan "Izinkan dari sumber ini" sendiri.
6. **Template email Reset Password berisi kode 6 digit** — reset password **tidak memakai link**, karena link sekali pakai bisa hangus lebih dulu oleh pemindai keamanan email (gejalanya: error `otp_expired` saat link diklik).

   > ⚠️ **Langkah manual wajib:** buka **Supabase Dashboard → Authentication → Email Templates** (`https://supabase.com/dashboard/project/_/auth/templates`) → **Reset password**. Ganti *Subject* menjadi `Kode Reset Password RutinKu` dan seluruh *Message body* dengan:
   > ```html
   > <h2>Reset Password RutinKu</h2>
   > <p>Masukkan kode berikut di aplikasi RutinKu untuk membuat password baru:</p>
   > <p style="font-size:28px;font-weight:bold;letter-spacing:6px">{{ .Token }}</p>
   > <p>Kode hanya bisa dipakai sekali. Abaikan email ini jika Anda tidak meminta reset password.</p>
   > ```
   > Pastikan **tidak ada** `{{ .ConfirmationURL }}` di template (jika link ikut terkirim dan dipindai, kodenya ikut hangus), lalu klik **Save**. Panjang kode di aplikasi adalah 6 digit (`Validators.otpLength`), sehingga pengaturan panjang OTP email di Supabase juga harus 6.

   Catatan: layanan email **bawaan** Supabase hanya mengirim **2 email per jam** dan hanya ke alamat anggota tim project. Untuk pemakaian nyata, pasang **SMTP sendiri** (mis. Resend atau Gmail SMTP) di pengaturan SMTP project Supabase.

---

## 6. Pengujian Otomatis & Analisis Kode

```bash
# Seluruh unit test & widget test (638 test)
flutter test

# Pengujian update dari dalam aplikasi: versi, rilis GitHub, unduhan, izin, lembar update, & konfigurasi tanda tangan
flutter test test/update_model_test.dart test/update_repository_test.dart test/update_notifier_test.dart test/update_sheet_test.dart test/update_config_test.dart

# Pengujian tampilan baru: kontras kedua tema, pilihan tema, kalender balok 3D, & bug yang diperbaiki
flutter test test/theme_contrast_test.dart test/theme_mode_test.dart test/block_calendar_test.dart test/ui_overhaul_regression_test.dart

# Pengujian Asisten: analisis, saran beserta buktinya, & layar percakapan
flutter test test/assistant_service_test.dart test/assistant_screen_test.dart

# Pengujian sistem log: AppLogger (file, rotasi, error & stack trace, log Supabase, sensor data) & layar Log Aplikasi
flutter test test/app_logger_test.dart test/log_viewer_screen_test.dart

# Pengujian Autentikasi: AuthService (mock GoTrueClient), Lupa Password, Masukkan Kode (OTP), Password Baru, dialog verifikasi email, & pesan error link
flutter test test/auth_service_test.dart test/auth_screens_test.dart

# Pengujian Habit Analytics: perhitungan AnalyticsService (data mock, tanggal acuan tetap) & layar Analitik
flutter test test/analytics_service_test.dart test/analytics_screen_test.dart

# Pengujian Progressive Habit Tracking: model, repository, notifier, HabitCard [+], & form target/satuan
flutter test test/progressive_habit_test.dart test/progressive_habit_ui_test.dart

# Pengujian aturan input terpusat (Validators: nama, telepon, target, email, password, kode OTP) & form Profil menggunakan FakeProfileRepository
flutter test test/validators_test.dart test/profile_form_test.dart

# Pengujian Supabase Cloud Sync (Fetch, Backup, Restore, data kosong, error, & JSON rusak) menggunakan MockSyncRepository (mocktail)
flutter test test/api_sync_test.dart

# Pengujian UI states SyncScreen (Loading, Empty, Success, Error) menggunakan MockSyncRepository (mocktail)
flutter test test/sync_screen_test.dart

# Pengujian validasi input tidak valid, empty state, dan izin notifikasi aman
flutter test test/edge_cases_test.dart

# Pemeriksaan kode statis (target: "No issues found!")
flutter analyze
```

Daftar lengkap skenario pengujian dan hasil terakhir ada di [checklist_mvp.md](checklist_mvp.md).

---

## 7. Build APK (Release Candidate)

```bash
cd rutinku_flutter
flutter test && flutter analyze      # pastikan semua lulus sebelum build
flutter build apk --release
# Hasil: build/app/outputs/flutter-apk/app-release.apk

# Pasang ke HP lewat kabel USB (data aplikasi tetap tersimpan)
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

* **Versi** diambil dari `version` di `pubspec.yaml` (saat ini `1.0.0-rc.1+3`: nama versi `1.0.0-rc.1`, *version code* `3`). Naikkan angka setelah `+` setiap membuat build baru agar bisa dipasang menimpa versi lama, dan ganti `rc.N` untuk RC berikutnya.
* **Tanda tangan (signing):** APK dari CI memakai **kunci rilis tetap** jika Secrets-nya sudah diisi (lihat di bawah). Build di laptop memakai *debug key* laptop itu, kecuali `RUTINKU_KEYSTORE_FILE` dan `RUTINKU_KEYSTORE_PASSWORD` diisi. Untuk Google Play masih perlu `applicationId` selain `com.example.rutinku_flutter`, dan izin `REQUEST_INSTALL_PACKAGES` harus dilepas karena Play membatasinya.
* **R8/shrinking:** build release memperkecil kode & resource. `android/app/src/main/res/raw/keep.xml` menjaga ikon notifikasi (`@mipmap/ic_launcher`) agar tidak terbuang; aturan ProGuard Gson untuk `flutter_local_notifications` (v19+) sudah otomatis.

### Kunci tanda tangan rilis (sekali saja)

Android hanya memasang update jika tanda tangannya **sama** dengan aplikasi yang terpasang. Sebelum ada kunci ini, setiap run GitHub Actions membuat *debug key* baru: kedelapan APK yang terbit sampai 29 Desember 2026 punya sertifikat yang berbeda-beda, jadi tidak satu pun bisa menimpa yang lain. Tag `v*` sengaja gagal di CI selama Secrets berikut belum diisi.

Jalankan di PowerShell. `openssl` sudah ada di Git for Windows, jadi Java tidak diperlukan.

1. Buat folder di luar repo dan kuncinya:

   ```powershell
   New-Item -ItemType Directory -Force "$HOME\kunci-rutinku"
   ```
   ```powershell
   & "C:\Program Files\Git\usr\bin\openssl.exe" req -x509 -newkey rsa:4096 -sha256 -days 18250 -nodes -subj "/CN=RutinKu" -keyout "$HOME\kunci-rutinku\kunci.pem" -out "$HOME\kunci-rutinku\sertifikat.pem"
   ```
2. Bungkus menjadi keystore. Perintah ini meminta password baru dua kali; nama alias harus `rutinku`:

   ```powershell
   & "C:\Program Files\Git\usr\bin\openssl.exe" pkcs12 -export -name rutinku -inkey "$HOME\kunci-rutinku\kunci.pem" -in "$HOME\kunci-rutinku\sertifikat.pem" -out "$HOME\kunci-rutinku\rutinku.p12"
   ```
   ```powershell
   Remove-Item "$HOME\kunci-rutinku\kunci.pem"
   ```
3. Isi GitHub Secrets (perintah kedua meminta password dari langkah 2):

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\kunci-rutinku\rutinku.p12")) | gh secret set RUTINKU_KEYSTORE_BASE64 -R Hengkylin/Rutinku
   ```
   ```powershell
   gh secret set RUTINKU_KEYSTORE_PASSWORD -R Hengkylin/Rutinku
   ```
4. **Cadangkan** `rutinku.p12` dan password-nya di dua tempat selain laptop ini, mis. pengelola password dan flashdisk. Isi Secrets tidak bisa dibaca kembali dari GitHub. Jika kunci hilang, semua pengguna harus menghapus lalu memasang ulang aplikasi. Jangan pernah memasukkannya ke Git.
5. Cocokkan: sidik jari dari perintah berikut harus sama dengan **Tanda tangan APK** di ringkasan run GitHub Actions berikutnya (penulisannya beda: tanpa titik dua dan huruf kecil).

   ```powershell
   & "C:\Program Files\Git\usr\bin\openssl.exe" x509 -in "$HOME\kunci-rutinku\sertifikat.pem" -noout -fingerprint -sha256
   ```

**Akibat bagi yang sudah memasang APK lama** (`v1.3.1` ke bawah dan `dev-latest` sebelum kunci ini): APK baru **ditolak** Android satu kali ini, karena kuncinya berganti. Langkahnya:

1. Buka **Cloud Sync**, tekan **Backup Data Lokal ke Cloud**, dan tunggu pesan berhasil.
2. Hapus RutinKu, pasang APK baru dari halaman **Releases**, lalu login. Rutinitas, riwayat, mood, dan pengingat kembali dari cloud.
3. Yang tidak kembali: foto momen (hanya tersimpan di HP), pilihan tema, dan log.

Setelah itu semua versi berikutnya bisa dipasang langsung di atasnya, dan data tidak tersentuh.

### CI/CD otomatis (GitHub Actions)

Workflow `.github/workflows/flutter-ci.yml` berjalan otomatis di GitHub:

| Pemicu | Yang dijalankan | Hasil |
|---|---|---|
| Push / Pull Request ke `main`, `v1.0`, `v1.0_dev`, `v1.1` | `flutter analyze` → `flutter test` → `flutter build apk --release` | Status ✅/❌ di tab **Actions**, tabel ringkasan **Total / Passed / Failed** di halaman run; APK di bagian **Artifacts** (14 hari) |
| Push ke `v1.0_dev` dan semua tes hijau | Semua langkah di atas + **Deploy Live** | Pre-release **`dev-latest`** di halaman **Releases** otomatis diganti APK terbaru (`RutinKu-dev-latest.apk`) untuk diuji tester |
| Push tag versi, mis. `v1.0.0-rc.2` | Semua langkah di atas + membuat **GitHub Release** | `RutinKu-v1.0.0-rc.2.apk` terlampir di halaman **Releases** (tag berisi `-` ditandai *pre-release*). Rilis tanpa `-` ditawarkan ke pengguna sebagai update di dalam aplikasi |

**Jika ada unit test yang gagal:** job *Analyze & Test* merah, daftar tes yang gagal tampil di ringkasan run, dan job **Build APK** serta **Deploy Live** tidak dijalankan (*skipped*). Akibatnya APK di `dev-latest` tetap versi terakhir yang lolos tes, sehingga tester tidak pernah menerima build yang rusak.

**Alur branch:**

| Branch | Fungsi |
|---|---|
| `main` / `v1.0` | Rilis yang sudah OK (`v1.0.0-rc.2`) |
| `v1.0_dev` | Penambahan fitur & perbaikan bug yang sedang diuji; setiap push hijau otomatis di-deploy ke `dev-latest` |
| `v1.1` | Rilis berikutnya hasil `v1.0_dev` (tag `v1.1.0`) |

Merilis versi baru:

```bash
# 1. Naikkan versi di rutinku_flutter/pubspec.yaml (mis. 1.0.0-rc.2+4), commit & push.
#    Nama tag harus sama dengan versi itu (tanpa "+4"); jika berbeda, CI gagal.
git tag v1.0.0-rc.2
git push origin v1.0.0-rc.2
```

> Versi Flutter di CI dikunci lewat `FLUTTER_VERSION` di workflow (saat ini `3.47.5`). Jika Flutter di laptop di-upgrade, ubah nilai ini juga.
> **Catatan rilis dibaca pengguna** di lembar update. Setelah rilis terbit, sunting catatannya di GitHub dengan bahasa sehari-hari; tautan dan nama akun dibuang otomatis oleh aplikasi.
> APK hasil build di laptop dan APK dari CI berbeda kunci, jadi tidak bisa saling menimpa: uninstall dulu jika berganti sumber APK.
> Langkah uji update di HP: [docs/Uji_Update_Aplikasi.md](docs/Uji_Update_Aplikasi.md).

---

## 8. Log Aplikasi (Menelusuri Masalah Saat Aplikasi Berjalan)

Aplikasi mencatat kejadian penting ke **logcat** dan ke **file di perangkat**, termasuk pada APK release, sehingga masalah dari penguji bisa ditelusuri.

**Yang dicatat:** baris pembuka setiap sesi (versi, mode build, versi Android), login/registrasi/reset password berhasil atau gagal (email disamarkan, mis. `h***@domain.com`), backup/restore/fetch cloud, kegagalan simpan/ubah rutinitas beserta error asli dan *stack trace*, jadwal pengingat notifikasi, error dari link email, error Flutter/aplikasi yang tidak tertangkap, serta log internal Supabase level INFO ke atas. **Tidak dicatat:** password, kode OTP, token.

**Format baris:** `2026-11-12 09:15:02.123 WARNING [rutinku.auth] Login h***@mail.com: gagal` (waktu, level, sumber, pesan; error & stack trace di baris berikutnya).

**Cara melihat:**
1. **Di HP:** tab **Milikku → Log Aplikasi**. Gunakan ikon **salin** untuk menyalin seluruh log lalu kirim ke pengembang (chat/email), ikon **muat ulang**, atau ikon **hapus**. Jika belum bisa login, **tekan lama logo** di halaman Login untuk membuka Log Aplikasi.
2. **Lewat kabel USB:** `adb logcat -s flutter` menampilkan baris log yang sama secara langsung.

**Penyimpanan:** file `rutinku_log.txt` di folder dokumen aplikasi; saat melewati ±512 KB file lama menjadi `rutinku_log.txt.1` (total maksimal ±1 MB). Log ikut terhapus jika aplikasi di-*uninstall* atau datanya dibersihkan.

---

## 9. Troubleshooting Singkat

| Masalah | Solusi |
|---|---|
| `NDK not found` / versi NDK tidak cocok | Install NDK `28.2.13676358` lewat SDK Manager. |
| Error `Unsupported class file major version` | Pastikan `JAVA_HOME` memakai JDK 17. |
| Error Kotlin incremental cache | Pastikan `kotlin.incremental=false` ada di `android/gradle.properties`, lalu `flutter clean && flutter pub get`. |
| Notifikasi tidak muncul | Aktifkan izin notifikasi & alarm presisi untuk RutinKu di pengaturan perangkat. Cek **Log Aplikasi**: harus ada baris `Pengingat #… dijadwalkan`; jika ada `Gagal menjadwalkan pengingat`, error-nya tercatat di baris berikutnya. |
| Penguji melaporkan masalah yang tidak bisa direproduksi | Minta penguji membuka **Milikku → Log Aplikasi**, tekan **salin**, lalu kirim isinya. Cocokkan versi pada baris `===== Aplikasi dimulai …`. |
| Email reset password berisi link, bukan kode 6 digit | Template **Reset password** di Supabase belum diganti/disimpan. Ikuti [bagian 5](#5-catatan-konfigurasi-khusus-android) poin 6, lalu minta kode baru. |
| Kode ditolak: *"Kode salah atau sudah kedaluwarsa"* | Pakai kode dari **email terbaru** (meminta kode baru membatalkan kode lama), masukkan sebelum kedaluwarsa, atau tekan **Kirim ulang kode**. |
| *"email rate limit exceeded"* / *"you can only request this after N seconds"* | Batas layanan email bawaan Supabase (2 email/jam). Tunggu, atau pasang SMTP sendiri. |
| Link verifikasi pendaftaran membuka browser, bukan aplikasi | Pastikan **Site URL** di Supabase berisi `io.supabase.rutinku://login-callback/`. |
| SnackBar merah *"Link dari email tidak valid…"* setelah link verifikasi dibuka | Link sudah kedaluwarsa atau sudah dipakai (atau dipindai sistem keamanan email lebih dulu). Login saja jika akun sudah terverifikasi, atau daftar/minta email verifikasi baru. |
| Update ditolak: *"Tanda tangan update ini berbeda…"* atau Android menampilkan *"App not installed"* | APK yang terpasang memakai kunci lain. Ikuti [bagian 7](#7-build-apk-release-candidate), "Akibat bagi yang sudah memasang APK lama". |
| Lembar update tidak muncul | Pengecekan otomatis paling sering tiap 12 jam, dan "Nanti" menunda 3 hari. Buka **Milikku → Update Aplikasi** untuk mengecek sekarang; `dev-latest` dan tag berisi `-` memang tidak ditawarkan. |
| Tag `v*` gagal di *Cocokkan tag* atau *Siapkan kunci* | Samakan tag dengan `version` di `pubspec.yaml`, atau isi Secrets kunci rilis. |
| Kamera tidak terbuka pada emulator | Pastikan konfigurasi kamera emulator Android disetel ke *VirtualizedScene* atau *Webcam0*, serta izin kamera diizinkan. |
