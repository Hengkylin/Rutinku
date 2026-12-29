# Arsitektur Sistem — RutinKu (Mobile Habit Tracker)

Dokumen ini menjelaskan tujuan, tumpukan teknologi, aturan kode, diagram dan alur sistem, entitas serta aturan data, integrasi Supabase, dan struktur proyek aplikasi *mobile* **RutinKu**.

## 1. Tujuan Aplikasi
Membantu pengguna (pelajar, mahasiswa, pekerja) membangun kebiasaan baru secara konsisten. Pengguna mencatat rutinitas harian di HP Android, mendapat pengingat pada jam yang ditentukan, melihat *streak* dan analitik, dan datanya tersimpan aman di *cloud* sehingga kembali saat berganti HP. Aplikasi bekerja **lokal dulu** (*local-first*): semua aksi langsung tersimpan di HP dan tetap berjalan tanpa internet, lalu disinkronkan ke Supabase.

## 2. Tumpukan Teknologi (*Tech Stack*)
* **Frontend (Mobile):** Flutter (Material 3 UI Toolkit).
* **Bahasa Pemrograman:** Dart (`^3.13.4`, mendukung *Null Safety* & *Object-Oriented*).
* **State Management:** Riverpod (`flutter_riverpod` — `AsyncNotifier` & `Notifier` untuk manajemen *state* reaktif).
* **Penyimpanan Lokal:** `shared_preferences` (`SharedPreferences` untuk persistensi data kebiasaan harian di perangkat).
* **Penyimpanan Rahasia:** `flutter_secure_storage` (sesi login Supabase dienkripsi dengan Android Keystore lewat `SecureSessionStorage`; backup Android dimatikan lewat `allowBackup="false"` + `data_extraction_rules.xml`).
* **Backend & Database (BaaS):** Supabase (`supabase_flutter` — **Supabase Auth** untuk autentikasi pengguna & **PostgreSQL JSONB** pada tabel `user_data` untuk Cloud Sync).
* **Sistem Notifikasi Lokal:** `flutter_local_notifications` & `timezone` (penjadwalan pengingat harian sesuai zona waktu lokal pengguna).
* **Kamera & Penyimpanan Media:** `image_picker` & `path_provider` (fitur *Visual Habit Journal* / *"Abadikan Momen"*).
* **Tanggal & Pengujian:** `intl`, `flutter_localizations` (pemilih jam berbahasa Indonesia), serta `flutter_test` & `mocktail` untuk pengujian unit/widget terisolasi.
* **Log & Diagnostik:** `logging` (logger bertingkat, juga dipakai Supabase) & `package_info_plus` (versi aplikasi di log dan pembanding update).
* **Update Aplikasi:** `http` (daftar rilis & unduhan dari GitHub Releases), `crypto` (sidik jari SHA-256), dan `PackageInstaller` Android lewat *MethodChannel* (`AppUpdater.kt`).
* **Visualisasi Data:** `fl_chart` (`BarChart` untuk grafik Komparasi Mingguan pada fitur *Habit Analytics*) dan `CustomPainter` untuk kalender balok 3D (tanpa paket 3D).

## 3. Aturan Kode
* **Bahasa:** teks UI, pesan error, komentar kode, dokumentasi, dan pesan commit memakai **Bahasa Indonesia**. Commit mengikuti *Conventional Commits* (mis. `fix(sync): ...`).
* **Lapisan tetap:** `screens/` & `widgets/` (UI) → `notifiers/` (state Riverpod) → `repositories/` (akses data) → `services/` (Supabase Auth, notifikasi, analitik, log). Layar tidak memanggil `Supabase.instance.client` secara langsung; autentikasi selalu lewat `AuthService`. Semua fitur yang punya state (kebiasaan, sinkron, profil) memakai Riverpod.
* **Satu sumber logika:** perubahan record (`toggleCheckIn`, `incrementProgress`, `decrementProgress`) ditulis sekali di `HabitModel` dan dipakai bersama oleh notifier (*optimistic UI*) dan repository (penyimpanan). Aturan input hanya ada di `Validators`; statistik hanya di `AnalyticsService`.
* **Tanggal "hari ini"** diambil dari `todayProvider`/`clockProvider`, bukan `DateTime.now()` di widget, agar tampilan berganti hari otomatis dan tes bisa memakai tanggal tetap.
* **Error & log:** setiap `catch` yang mengubah error menjadi pesan pengguna mencatat error aslinya lebih dulu (`AppLogger`). Password, kode OTP, dan token tidak pernah dicatat; email disamarkan.
* **Tampilan:** arah desain dan alasannya ada di `DESIGN.md` di root repo. Warna hanya dari `AppPalette.of(context)` (tema terang & gelap), tidak ada `Color(0x...)` atau `Colors.x` di luar `lib/theme/`. Toska hanya berarti "sudah selesai". Nama hari dan bulan lewat `DateId`.
* **Komponen bersama:** `PrimaryButton`, `showAppSnackBar`, `authInputDecoration`, `AuthHeader`, `ReminderTimeField`, `ScheduleDaysField`, `HabitTargetFields`; tidak menulis ulang tampilan yang sama di layar lain.
* **Pengujian:** tes tidak pernah menghubungi Supabase sungguhan atau plugin perangkat (mock `mocktail`, `SharedPreferences.setMockInitialValues`, override provider). `flutter analyze` harus bersih dan seluruh tes hijau; CI membatalkan build & deploy jika ada yang gagal.

## 4. Diagram Arsitektur

```mermaid
flowchart LR
  subgraph UI["Antarmuka (screens & widgets)"]
    D[Dashboard / Kalender / Analitik / Milikku]
    C[Asisten]
    S[Cloud Sync & Pengingat]
    A[Login / Daftar / Reset password]
  end
  subgraph State["State (Riverpod)"]
    HN[HabitNotifier]
    AS[AutoSyncNotifier]
    SN[SyncNotifier]
    PN[ProfileNotifier]
    AN[AssistantNotifier]
    TN[ThemeModeNotifier]
    UN[UpdateNotifier]
  end
  subgraph Data["Akses data & layanan"]
    HR[HabitRepository]
    SR[SyncRepository]
    PR[ProfileRepository]
    AU[AuthService]
    NS[NotificationService]
    AT[AssistantService + AnalyticsService]
    UR[UpdateRepository]
    UP[AppUpdater]
  end
  subgraph HP["Perangkat Android"]
    SP[(SharedPreferences)]
    KS[(Secure storage / Keystore)]
    AL[Alarm notifikasi]
    PI[Pemasang aplikasi Android]
  end
  GH[GitHub Releases]
  subgraph SB["Supabase"]
    AUTH[Supabase Auth]
    DB[(PostgreSQL: user_data & users)]
  end
  D --> HN --> HR --> SP
  HR --> NS --> AL
  HN -. perubahan .-> AS --> SR
  S --> SN --> SR
  SR --> DB
  SR --> SP
  A --> AU --> AUTH
  AUTH -. sesi login .-> KS
  D --> PN --> PR --> DB
  C --> AN --> AT
  HN -. daftar rutinitas .-> AN
  D --> TN --> SP
  D --> UN --> UR --> GH
  UN --> UP --> PI
```

## 5. Alur Sistem (*System Flow*)
1. **Autentikasi Penuh (Supabase Auth):** Aplikasi memeriksa sesi aktif (`AuthService.currentUser`). Jika pengguna belum masuk (`currentUser == null`), aplikasi menampilkan `LoginScreen` (`/login`). Sesi login dikelola otomatis oleh SDK `supabase_flutter`. Semua pemanggilan Supabase Auth lewat **`AuthService`** (`services/auth_service.dart`), yang menerima `GoTrueClient` lewat konstruktor agar bisa diganti *mock* saat pengujian.
   * **Register + Verifikasi Email** — `RegisterScreen` (`/register`) memanggil `signUp`. Project Supabase mewajibkan konfirmasi email (`mailer_autoconfirm: false`), sehingga `signUp` tidak mengembalikan sesi; layar menampilkan dialog wajib *"Silakan cek email Anda untuk verifikasi"* lalu mengarahkan ke Login (bukan ke Beranda). Link verifikasi di email diarahkan ke *Site URL* `io.supabase.rutinku://login-callback/` sehingga membuka aplikasi lewat *deep link*. Jika suatu saat "Confirm email" dimatikan di Supabase, sesi langsung aktif dan pengguna masuk ke Beranda.
   * **Reset Password dengan Kode OTP (3 langkah)** — reset password memakai **kode 6 digit**, bukan link. Link sekali pakai terbukti hangus sebelum diketuk (error `otp_expired`), kemungkinan karena dipindai sistem keamanan email; kode yang diketik manual tidak bisa "terpakai" oleh pemindai.
     1. **Lupa Password** — `ForgotPasswordScreen` (`/forgot-password`) memanggil `AuthService.resetPassword(email)` → `resetPasswordForEmail(email)`. Supabase mengirim email dari template *Reset password* yang berisi `{{ .Token }}` (lihat [bagian 5](#5-konfigurasi-supabase-dashboard--deep-link)). Layar menampilkan SnackBar *"Kode reset telah dikirim ke email Anda"* lalu membuka `VerifyResetCodeScreen` dengan email tersebut.
     2. **Masukkan Kode** — `VerifyResetCodeScreen` memvalidasi kode (`Validators.validateOtpCode`: hanya angka, tepat 6 digit), lalu memanggil `AuthService.verifyRecoveryCode(email, code)` → `verifyOTP(email, token, type: OtpType.recovery)`. Jika benar, Supabase membuat sesi recovery dan layar diganti (`pushReplacement`) dengan `UpdatePasswordScreen`. Kode salah/kedaluwarsa dipetakan oleh `AuthService.recoveryCodeErrorMessage()` menjadi pesan yang jelas. Tombol **Kirim ulang kode** memanggil `resetPassword` lagi.
     3. **Password Baru** — `UpdatePasswordScreen` memvalidasi password baru (minimal 6 karakter) dan konfirmasinya (harus sama), memanggil `AuthService.updatePassword()` → `updateUser(UserAttributes(password: ...))`, menampilkan SnackBar sukses, lalu ke Beranda (sesi recovery sudah login).
   * **Listener status auth di `App`** — `App` (`app.dart`) berlangganan `AuthService.onAuthStateChange` **hanya untuk error**. `verifyOTP` tipe recovery juga memancarkan `AuthChangeEvent.passwordRecovery`, tetapi `App` sengaja tidak bernavigasi karena event itu (layar kode yang membuka Password Baru), agar layar tidak terbuka dua kali. Error dari link email (mis. link verifikasi pendaftaran kedaluwarsa/sudah dipakai, atau dibuka di HP lain) diubah oleh `AuthService.linkErrorMessage()` menjadi SnackBar merah lewat `navigatorKey` global; error lain (mis. refresh token kedaluwarsa) diabaikan.
2. **Manajemen Kebiasaan Lokal (CRUD & Optimistic UI):** Seluruh operasi pembuatan, pembaruan, *check-in* harian, pencatatan refleksi mood/istirahat, dan penghapusan kebiasaan dikelola secara reaktif oleh `HabitNotifier` dan disimpan secara persisten di penyimpanan lokal menggunakan `SharedPreferences` (key: `rutinku_habits`).
3. **Sinkronisasi Cloud (Supabase JSONB):** Melalui `SyncScreen` → `SyncNotifier` → `SyncRepository`, pengguna dapat menarik pratinjau data dari *cloud* (**Fetch**), mencadangkan seluruh JSON kebiasaan lokal ke tabel PostgreSQL `user_data` menggunakan operasi `upsert` (**Backup**), atau memulihkan data dari *cloud* ke `SharedPreferences` lokal (**Restore**). Sejak v1.3.0, `AutoSyncNotifier` menjalankan **sinkron otomatis**: backup 5 detik setelah data berubah, restore otomatis bila data HP kosong pada sinkron pertama atau bila hanya *cloud* yang berubah (dari HP lain), meminta pilihan pengguna bila keduanya berubah, dan mencoba ulang saat offline (status tampil sebagai titik warna di ikon cloud Dashboard).
4. **Kalkulasi Streak Dinamis:** `HabitModel` menghitung jumlah *streak* harian secara dinamis berdasarkan riwayat `records` (`HabitRecord`), termasuk toleransi hari berjalan (*grace period*) dan pelestarian *streak* pada hari istirahat (`status: 'rest'`). Satu hari dianggap selesai lewat `isCompletedOn()`: target 1 → status `'completed'`; target > 1 → `currentValue >= targetValue`. Saat target 1 diubah menjadi angka, `HabitModel.withTarget()` mengisi angka pada hari yang sudah dicentang agar *streak* tidak hilang.
   * **Progressive Habit Tracking:** logika perubahan record ditulis sekali di `HabitModel` (`incrementProgress` dan `toggleCheckIn`, keduanya memakai `copyWith` sehingga mood/catatan/foto/progres tidak hilang), lalu dipakai bersama oleh `HabitNotifier` (*optimistic UI*) dan `HabitRepository` (persisten). Tombol **[+]** di `HabitCard` memanggil `incrementHabitProgress`; record baru berstatus `'pending'` dan otomatis menjadi `'completed'` saat target tercapai. `toggleCheckIn` membalik status `completed` ↔ `pending` dan menolak menandai selesai habit progresif yang belum mencapai target.
5. **Notifikasi Lokal & Visual Habit Journal:**
   * `NotificationService` menjadwalkan pengingat pada sistem operasi Android berdasarkan jam `reminderTime` tanpa bergantung pada *server push* eksternal: satu alarm harian untuk rutinitas setiap hari, atau satu alarm mingguan per hari terjadwal; hari yang sudah selesai, diliburkan, atau dilewati tidak diingatkan lagi (`HabitModel.isSettledOn`). Ikon lonceng di Dashboard membuka `ReminderScreen` (daftar jadwal & status hari ini).
   * `CameraHelper` menangkap foto melalui kamera perangkat dan menyimpannya secara permanen di direktori dokumen aplikasi, lalu menautkan path file ke `HabitRecord.momentImagePath`.
6. **Profil Pengguna (Riverpod):** `ProfileScreen` (tab kelima **Milikku** / `/profile`) hanya menampilkan state `profileNotifierProvider`:
   * **`ProfileNotifier`** (`notifiers/profile_notifier.dart`, `AsyncNotifier` *autoDispose*) — `build()` memanggil `ProfileRepository.fetchProfile()`; `retry()` untuk tombol **Coba Lagi**; `save(name, phone)` memanggil `updateProfile` lalu memperbarui state. *Retry* otomatis Riverpod dimatikan; karena *autoDispose*, profil dimuat ulang setiap halaman dibuka sehingga selalu milik akun yang login.
   * **`ProfileScreen`** — *loading* (`profile_loading`), *error* + **Coba Lagi** (`profile_error_state`), *empty state* "Profil belum diisi" (`profile_empty_state`), lalu `ProfileForm` berisi data.
   * **`ProfileForm`** — hanya input, validasi (`Validators`), dan *loading* simpan (`PrimaryButton` nonaktif, tidak bisa *double tap*); SnackBar sukses/error.
   * **`ProfileRepository`** — hanya request ke tabel Supabase `users` (`select` & `update` milik pengguna yang login) dan cache lokal per akun; jika tabel belum ada (kode `42P01`/`PGRST205`) memakai cache.
7. **Habit Analytics (*Exploratory Data Analysis*):** `AnalyticsScreen` (tab ketiga **Analitik** di `MainScreen`) membaca daftar kebiasaan dari `habitNotifierProvider`, lalu menyerahkan seluruh perhitungan statistik ke **`AnalyticsService`** (`services/analytics_service.dart`). Layar hanya menampilkan hasil; tidak ada rumus statistik di widget.
   * **`AnalyticsService(habits, now: ...)`** — kelas Dart murni (tanpa UI, Riverpod, maupun penyimpanan). Tanggal acuan `now` dapat diinjeksi (default: hari ini) sehingga hasil uji tidak bergantung pada tanggal dijalankan. Definisi "selesai" selalu memakai `HabitModel.isCompletedOn()`, jadi habit progresif ikut dihitung dengan benar.
   * `getMostConsistentHabit()` — habit dengan persentase hari selesai tertinggi dalam 30 hari terakhir; jika seri, dipilih *streak* tertinggi (`HabitModel.streakCountOn(now)`).
   * `trackedSince(habit)` — tanggal mulai rutinitas (dari `id` atau record pertamanya). Hari sebelum itu tidak pernah dihitung sebagai kegagalan.
   * `daySummary(day)` / `recentDays(n)` — "3 dari 5" untuk satu hari; dipakai bersama oleh angka besar Dashboard, kalender balok, `MonthGrid`, dan Asisten sehingga angkanya selalu sama. Rutinitas yang tidak dijadwalkan atau diliburkan (`'rest'`) bukan target.
   * `getMostMissedDay()` / `missedPerWeekday()` — jadwal yang tidak selesai per hari dalam 28 hari terakhir, termasuk hari yang tidak dibuka sama sekali. Libur tidak dihitung; hari ini baru dihitung bila sengaja ditandai "Lewati".
   * `tally()`, `getWeeklyCompletionRates()` & `getWeeklyProgressComparison()` — jumlah jadwal selesai ÷ jumlah jadwal untuk 7 hari terakhir dan 7 hari sebelumnya, serta selisihnya (positif = membaik).
   * Tampilan: 2 kartu ringkasan (Paling konsisten & Paling sering terlewat), `BarChart` dua batang "Minggu Lalu" vs "Minggu Ini" (0 sampai 100%) dengan teks selisih berikon, grafik terlewat per hari, konsistensi tiap rutinitas, dan tombol **Minta saran ke Asisten**.
8. **Aturan Input & Komponen UI Bersama (DRY):** aturan dan tampilan yang sebelumnya disalin di beberapa layar kini ditulis sekali:
   * **`Validators`** (`utils/validators.dart`) — satu-satunya sumber aturan input: `normalize`/`normalizeOptional`, `validateName`, `validatePhone`, `validateTargetValue`/`parseTargetValue`, `validateEmail`, `validatePassword` (minimal 6 karakter, tidak di-trim), `validatePasswordConfirmation`, dan `validateOtpCode` (tepat `otpLength` = 6 digit). Dipakai oleh Login, Register, Lupa Password, Masukkan Kode, Password Baru, `ProfileForm`, dan `HabitTargetFields`; tidak ada regex atau aturan panjang yang ditulis ulang di layar.
   * **`authInputDecoration()`** (`widgets/auth_input_decoration.dart`) — gaya `TextFormField` seragam untuk kelima layar autentikasi (Login, Register, Lupa Password, Masukkan Kode, Password Baru).
   * **`AuthPage`, `AuthHeader`, `SwingIn`** (`widgets/auth_header.dart`) — kerangka, judul, dan ayunan logo sekali jalan untuk semua layar autentikasi.
   * **`showAppSnackBar()`** (`widgets/app_snackbar.dart`) — SnackBar seragam (merah untuk error, navy untuk lainnya) di semua layar.
   * **`AppPanel`, `StateMessage`, `ShareBar`, judul halaman** (`widgets/page_parts.dart`) — wadah, pesan kosong/gagal, dan batang porsi yang sama di semua layar.
   * **`errorText()`** (`utils/error_text.dart`) — pesan error ramah tanpa awalan "Exception: "; dipakai UI dan `ProfileRepository`.
   * **Form rutinitas** — `habitInputDecoration()`, `HabitFieldLabel`, `HabitSheetHeader` (`widgets/habit_form_parts.dart`) dipakai form Tambah & Edit; tombol simpan form Tambah/Edit/Refleksi memakai `PrimaryButton`; sheet dibuka hanya lewat `AddHabitBottomSheet.show` / `EditHabitBottomSheet.show` (`showHabitFormSheet`, `widgets/habit_sheet.dart`).
   * **`AppPalette` & `AppTheme`** (`theme/`) — palet terang & gelap satu sumber dan gaya semua komponen Material; layar tidak menulis kode warna sendiri.
   * **`deleteHabitWithUndo` & `showHabitMenu`** (`widgets/habit_actions.dart`) — hapus dengan tombol "Batal" (kembali ke posisi semula) dan menu kartu (ketuk atau tekan lama).
   * Dijaga otomatis oleh `test/refactor_guard_test.dart` (P9).
9. **Kalender Balok 3D:** `BlockCalendar` (`widgets/blocks/block_calendar.dart`) menggambar 28 hari terakhir sebagai 4 × 7 balok dengan `CustomPainter`; hitungan proyeksi, urutan gambar, dan pencahayaannya ada di `block_geometry.dart`. Geser untuk memutar, ketuk balok atau pakai tombol panah untuk memilih hari; pembaca layar mendapat nilai tiap hari ("Kemarin: 3 dari 5 selesai"). Semua animasi memeriksa `reduceMotion(context)` dan berhenti sendiri. `WeekBlocks` (7 hari di kartu), `BlockCheckButton` (tombol check-in), dan `BlockFigure` (ilustrasi keadaan kosong) memakai bentuk yang sama.
10. **Asisten (di perangkat):** `AssistantScreen` (tab keempat **Asisten**) → `AssistantNotifier` → **`AssistantService`** (`services/assistant_service.dart`), kelas Dart murni berbasis aturan. Tidak memakai internet, API key, atau model bahasa; percakapan hanya di memori dan hilang saat aplikasi ditutup atau logout.
   * `reply(question)` mengenali nama rutinitas atau topik (hari ini, besok, ringkasan minggu, hari terlewat, konsisten, perlu perhatian, saran, hari beruntun, privasi) lalu menjawab dengan angka dari `AnalyticsService`. Pertanyaan di luar itu dijawab apa adanya: belum bisa.
   * Saran (`AssistantProposal`) dibuat dari 28 hari sebelum hari ini, minimal 7 jadwal: turunkan target yang jarang tercapai, liburkan hari yang selalu gagal, pasang pengingat, atau kaitkan ke rutinitas terjaga yang jamnya berdekatan. Setiap saran menyebut buktinya.
   * Tombol saran membuka form Edit yang sudah terisi (`proposal.applyTo(habit terbaru)`); data baru berubah setelah pengguna menekan **Simpan perubahan**.
11. **Tema Terang & Gelap:** `themeModeProvider` (`notifiers/theme_mode_notifier.dart`): Sistem (bawaan), Terang, atau Gelap; dipilih di **Milikku** dan disimpan di `rutinku_theme_mode`. `main()` membacanya sebelum frame pertama agar tidak berkedip. Layar pembuka Android mengikuti tema sistem (`values-night/colors.xml`).
12. **Log Aplikasi (Tracing saat Aplikasi Berjalan):** `AppLogger` (`services/app_logger.dart`) disiapkan paling awal di `main()` dan mendengarkan `Logger.root` dari package `logging`, sehingga log aplikasi (`rutinku.<area>`, mis. `rutinku.auth`, `rutinku.habit`, `rutinku.sync`, `rutinku.notifikasi`) dan log internal Supabase (`supabase.*`) tercatat di satu tempat.
   * Setiap baris (`waktu LEVEL [sumber] pesan`, diikuti error & maksimal 15 baris *stack trace*) dicetak ke logcat dan ditulis ke `rutinku_log.txt` di folder dokumen aplikasi; file dirotasi ke `rutinku_log.txt.1` saat melewati ±512 KB.
   * `installErrorHandlers()` memasang `FlutterError.onError` dan `PlatformDispatcher.instance.onError` sehingga error yang tidak tertangkap ikut tercatat (level SEVERE/SHOUT) tanpa menutup aplikasi. `logStartup()` mencatat versi (`package_info_plus`), mode build, dan versi OS di awal setiap sesi.
   * Level minimum **INFO**: log FINE/FINEST Supabase (berisi URL *deep link* dengan kode) tidak pernah tersimpan. Password, kode OTP, dan token tidak dicatat; email disamarkan dengan `AppLogger.maskEmail()`. Supabase diinisialisasi dengan `debug: false` agar log tidak tercetak ganda.
   * Lapisan data mencatat error asli sebelum diubah menjadi pesan untuk pengguna: `HabitNotifier._write()` (rollback + log + pesan), `AuthService._traced()` (berhasil/gagal tiap aksi auth), `SyncNotifier` (fetch/backup/restore), `NotificationService` (izin & jadwal pengingat), `ProfileRepository`, `CameraHelper`, serta listener error auth di `App`.
   * `LogViewerScreen` menampilkan log (maks. 1.500 baris terakhir), menyalin seluruh log ke clipboard, dan menghapusnya dengan konfirmasi. Dibuka dari **Milikku → Log Aplikasi** atau dengan menekan lama logo di `LoginScreen` (untuk masalah sebelum login).
13. **Update dari Dalam Aplikasi:** `MainScreen` memanggil `UpdateNotifier.checkAutomatically()` setelah layar pertama tampil dan setiap aplikasi kembali ke depan, tanpa ditunggu. Pengecekan ke GitHub paling sering tiap 12 jam; di antaranya, dan saat offline, dipakai hasil terakhir yang tersimpan.
   * **Pilihan rilis:** `UpdateRepository.fetchLatestStable()` membaca `api.github.com/repos/Hengkylin/Rutinku/releases` (publik, tanpa token) dan memilih **versi stabil tertinggi**. Draft, *pre-release*, `dev-latest`, tag berisi `-`, dan rilis tanpa APK ber-sidik jari dilewati (`AppRelease.fromGitHub`).
   * **Pemberitahuan:** `UpdateSheet` terbuka sendiri hanya jika tidak ada form atau dialog lain yang terbuka. Menutupnya menunda pemberitahuan versi itu 3 hari; titik di tab Milikku dan baris **Update Aplikasi** tetap ada.
   * **Alur:** izin memasang → unduh ke folder cache (`update/`) → cocokkan ukuran & SHA-256 → `AppUpdater.verify()` membandingkan nama paket, versi, `minSdk`, dan tanda tangan dengan aplikasi terpasang → `PackageInstaller` menampilkan dialog konfirmasi Android. Pengalihan unduhan hanya diikuti ke HTTPS milik GitHub.
   * **Kegagalan:** setiap penyebab adalah satu nilai `UpdateProblem` beserta pesan untuk pengguna. Kegagalan pengecekan otomatis hanya masuk log (`rutinku.update`).
   * **Data:** Android mempertahankan data aplikasi karena `applicationId` dan tanda tangannya sama. Syaratnya, APK rilis memakai satu kunci tetap (`RUTINKU_KEYSTORE_*` di GitHub Secrets) dan nama tag sama dengan versi di `pubspec.yaml`; CI menggagalkan tag yang tidak memenuhi keduanya.
14. **Panduan Awal & Preferensi:** `OnboardingScreen` muncul sekali per HP sebelum Login atau Beranda (juga setelah update dari versi tanpa panduan) dan bisa dibuka lagi dari **Milikku → Panduan Aplikasi**. Tiga halaman mengenalkan fitur; halaman keempat mengatur tema, izin notifikasi, dan jam pengingat bawaan (`defaultReminderProvider`) yang mengisi form tambah rutinitas. `main()` membaca `OnboardingStore` sebelum layar pertama, dan selama panduan tampil izin notifikasi diminta oleh panduan itu. Isi tiap halaman beranimasi sekali saat halamannya tiba (`guide_motion.dart`), dan langsung lengkap bila "Kurangi animasi" aktif di sistem.

## 6. Entitas & Skema Penyimpanan Data

### A. Penyimpanan Lokal (`SharedPreferences`)
Key utama: `rutinku_habits` (berisi string JSON array dari daftar `HabitModel`).

* **`HabitModel`:**
  * `id` (`String`) — Identitas unik kebiasaan.
  * `title` (`String`) — Nama rutinitas/kebiasaan.
  * `category` (`String?`) — Kategori kebiasaan (mis. Kesehatan, Belajar, Kehidupan).
  * `reminderTime` (`String?`) — Jam pengingat harian dalam format `"HH:mm"`.
  * `parentHabitId` (`String?`) — Referensi ID kebiasaan induk untuk fitur *Habit Stacking*.
  * `targetValue` (`int`, default `1`) — Target angka harian (*Progressive Habit*); data lama tanpa field ini dibaca sebagai `1`.
  * `unit` (`String?`) — Satuan target (mis. `"gelas"`, `"menit"`, `"halaman"`).
  * `scheduledDays` (`List<int>`) — Hari terjadwal (`1` = Senin … `7` = Minggu); kosong = setiap hari (juga untuk data lama).
  * `records` (`List<HabitRecord>`) — Riwayat pelaksanaan harian.
* **`HabitRecord`:**
  * `date` (`String`) — Tanggal pencatatan (`yyyy-MM-dd`).
  * `status` (`String`) — Status pelaksanaan (`'completed'`, `'pending'`, `'skipped'`, atau `'rest'`).
  * `currentValue` (`int`, default `0`) — Progres angka pada tanggal tersebut.
  * `mood` (`String?`) — Emoji suasana hati saat refleksi.
  * `note` (`String?`) — Catatan jurnal singkat pengguna.
  * `momentImagePath` (`String?`) — Path lokal foto hasil fitur *"Abadikan Momen"*.

Cache profil per akun: `rutinku_profile_name__<userId>` dan `rutinku_profile_phone__<userId>` (dipakai jika tabel `users` belum tersedia).

### B. Database Cloud (Supabase PostgreSQL — Tabel `user_data`)
Menggunakan strategi **Cloud Save JSONB** per pengguna (RLS aktif, kebijakan `auth.uid() = user_id`):
* `user_id` (`UUID`, Primary Key / Unique, berelasi dengan pengguna pada **Supabase Auth**).
* `sync_data` (`JSONB`) — Menyimpan objek `{ "habits": "<localJsonString>" }` yang disinkronkan melalui `upsert(..., onConflict: 'user_id')`.
* `updated_at` (`timestamptz`) — waktu backup terakhir; diperbarui otomatis oleh trigger `user_data_set_updated_at` setiap baris diubah (migration Desember 2026).

### C. Database Cloud (Supabase PostgreSQL — Tabel `users`)
Dipakai oleh fitur Profil:
* `id` (`UUID`) — ID pengguna Supabase Auth (filter `eq('id', userId)`).
* `name` (`text`) — Nama pengguna (sudah di-trim).
* `phone` (`text`, *nullable*) — Nomor telepon; `null` jika dikosongkan.

* `created_at`, `updated_at` (`timestamptz`) — `updated_at` diperbarui otomatis oleh trigger `users_set_updated_at`.

Keamanan & pembuatan baris (migration `create_users_profile_table`, Desember 2026):
* `id` berelasi ke `auth.users(id)` (`on delete cascade`).
* *Row Level Security* aktif: pengguna hanya bisa `select` dan `update` barisnya sendiri (`auth.uid() = id`).
* Trigger `on_auth_user_created` membuat baris kosong untuk setiap akun baru, karena aplikasi memakai `update` (tanpa baris, update tidak berpengaruh). Akun lama sudah diisi saat migration.

> **Catatan review:** sebelum migration ini tabel `users` belum ada, sehingga `ProfileRepository` mensimulasikan request (kode `42P01`/`PGRST205`) dan profil hanya tersimpan di HP. Cache profil lokal (`rutinku_profile_name`, `rutinku_profile_phone`) belum dipisahkan per akun.

### D. Kunci lain di perangkat
| Kunci | Isi |
| --- | --- |
| `rutinku_auto_sync_enabled`, `rutinku_last_sync_at`, `rutinku_sync_pending` | Status sinkron otomatis |
| `rutinku_sync_base`, `rutinku_sync_uploading` | Isi daftar pada sinkron terakhir dan isi yang sedang dikirim, pembanding untuk tahu sisi mana yang berubah |
| `rutinku_data_owner` | ID akun pemilik data rutinitas lokal |
| `<kunci>__<userId>` | Simpanan data akun lain yang sedang tidak login |
| `sb-<project-ref>-auth-token` (secure storage) | Sesi login Supabase, terenkripsi Android Keystore |
| `rutinku_theme_mode` | Pilihan tema: `system`, `light`, atau `dark` |
| `rutinku_onboarding_done` | Panduan awal sudah selesai atau dilewati |
| `rutinku_reminder_stamp` | Versi aplikasi & zona waktu saat semua pengingat terakhir disusun |
| `rutinku_default_reminder` | Jam pengingat bawaan "HH:mm" untuk rutinitas baru; kosong = tanpa pengingat |
| `rutinku_update_checked_at`, `rutinku_update_release` | Waktu cek update terakhir dan rilis stabil yang ditemukan |
| `rutinku_update_snoozed_version`, `rutinku_update_snoozed_until` | Pemberitahuan update yang ditunda |
| `update/rutinku-<versi>.apk` (folder cache) | APK yang sudah diunduh dan diperiksa; dihapus setelah terpasang |
| `rutinku_log.txt` (+ `.1`) | Log aplikasi berotasi di folder dokumen aplikasi |

## 7. Aturan Data
* **Lokal dulu:** setiap perubahan ditulis ke `SharedPreferences` terlebih dahulu; *cloud* hanya cadangan (*snapshot*) seluruh daftar per akun, bukan sinkron per baris.
* **Tulis berurutan:** semua operasi tulis `HabitRepository` (baca seluruh daftar → ubah → tulis ulang) berjalan di antrian `_locked()`, sehingga ketukan cepat tidak saling menimpa.
* **Record tidak dibuat ulang:** perubahan record memakai `copyWith`, agar progres, mood, catatan, dan foto tidak hilang.
* **Kompatibel ke belakang:** field baru selalu punya nilai bawaan di `fromMap` (`targetValue` = 1, `currentValue` = 0, `scheduledDays` kosong = harian), sehingga data dan backup lama tetap terbaca.
* **Sinkron tidak menimpa diam-diam:** setiap putaran membaca *cloud* dulu dan membandingkannya dengan isi sinkron terakhir. Hanya HP yang berubah → dikirim; hanya *cloud* yang berubah → diambil; keduanya berubah, atau HP berisi data tetapi belum pernah sinkron → berhenti (`conflict`) sampai pengguna memilih Backup atau Restore.
* **Gagal simpan tidak menghapus yang lain:** bila satu operasi gagal saat operasi lain berjalan, layar dibaca ulang dari penyimpanan, bukan dikembalikan ke daftar lama.
* **Data per akun:** data rutinitas satu akun tidak pernah ditampilkan atau di-*backup* ke akun lain; saat berganti akun data lama disimpan terpisah, bukan dihapus.
* **Pengingat mengikuti data:** setiap kali daftar rutinitas diganti dari luar (restore, ganti akun), semua pengingat disusun ulang. Hal yang sama terjadi saat aplikasi dibuka setelah diperbarui atau HP pindah zona waktu, karena alarm di Android bertahan dengan ID dan zona waktu lamanya (`HabitRepository.refreshReminders`).
* **Rahasia tidak dalam teks biasa:** token sesi hanya di secure storage; data aplikasi dikecualikan dari backup Android (`allowBackup="false"`, `data_extraction_rules.xml`).
* **Akses database dibatasi per pengguna:** tabel `user_data` memakai *Row Level Security* dengan kebijakan `auth.uid() = user_id`, sehingga satu akun hanya bisa membaca dan menulis barisnya sendiri.

## 8. Integrasi Supabase
| Operasi | Pemanggil | Panggilan Supabase |
| --- | --- | --- |
| Login | `AuthService.login` | `auth.signInWithPassword` |
| Daftar akun | `AuthService.register` | `auth.signUp` (perlu verifikasi email) |
| Kirim kode reset | `AuthService.resetPassword` | `auth.resetPasswordForEmail` |
| Verifikasi kode reset | `AuthService.verifyRecoveryCode` | `auth.verifyOTP(type: recovery)` |
| Ganti password | `AuthService.updatePassword` | `auth.updateUser(password)` |
| Logout | `SyncRepository.signOut` | `auth.signOut` |
| Pratinjau data cloud | `SyncRepository.fetchHabitsFromCloud` | `from('user_data').select().eq('user_id', id).maybeSingle()` |
| Backup | `SyncRepository.backupHabitsToCloud` | `from('user_data').upsert({...}, onConflict: 'user_id')` |
| Restore | `SyncRepository.restoreHabitsFromCloud` | `select` seperti pratinjau, lalu menimpa `rutinku_habits` di HP |
| Muat profil | `ProfileRepository.fetchProfile` | `from('users').select('name, phone').eq('id', id).maybeSingle()` |
| Ubah profil | `ProfileRepository.updateProfile` | `from('users').update({name, phone}).eq('id', id)` |

## 9. Struktur Direktori Proyek

Proyek ini mengadopsi arsitektur modular Flutter dengan pemisahan tanggung jawab (*Separation of Concerns*) berbasis Riverpod:

```text
rutinku_flutter/
│
├── lib/
│   ├── main.dart                         # Entri utama, inisialisasi Supabase, Notifikasi, & ProviderScope
│   ├── app.dart                          # Root MaterialApp, pengecekan sesi awal, navigatorKey, & listener error auth (link email)
│   │
│   ├── routes/                           # Manajemen navigasi terpusat
│   │   └── app_routes.dart               # Definisi rute (/login, /register, /forgot-password, /dashboard, dll.)
│   │
│   ├── models/                           # Struktur cetak biru data & serialisasi JSON
│   │   ├── app_release.dart              # AppRelease: rilis stabil GitHub yang APK-nya bisa diperiksa
│   │   ├── app_version.dart              # AppVersion: baca & bandingkan nomor versi
│   │   ├── update_problem.dart           # UpdateProblem: alasan update gagal & pesannya
│   │   └── habit_model.dart              # HabitModel & HabitRecord (streak, progress, momentImagePath)
│   │
│   ├── repositories/                     # Lapisan akses data (Lokal & Cloud)
│   │   ├── habit_repository.dart         # Operasi CRUD lokal di SharedPreferences & pemicu jadwal pengingat
│   │   ├── profile_repository.dart       # Muat & ubah profil di tabel Supabase `users` + cache lokal per akun
│   │   ├── update_repository.dart        # Daftar rilis GitHub, unduhan APK + SHA-256, catatan pengecekan
│   │   └── sync_repository.dart          # Operasi Fetch, Backup (upsert), & Restore JSONB ke Supabase
│   │
│   ├── notifiers/                        # Logika bisnis & State Management (Riverpod)
│   │   ├── habit_notifier.dart           # AsyncNotifier kebiasaan (Optimistic UI, check-in, foto momen)
│   │   ├── today_notifier.dart           # todayProvider: tanggal aktif, berganti otomatis saat 00:00 & resume
│   │   ├── profile_notifier.dart         # ProfileNotifier (AsyncNotifier autoDispose): muat, retry, simpan profil
│   │   ├── default_reminder_notifier.dart # defaultReminderProvider: jam pengingat bawaan rutinitas baru
│   │   ├── theme_mode_notifier.dart      # themeModeProvider: Sistem / Terang / Gelap, tersimpan di perangkat
│   │   ├── assistant_notifier.dart       # Percakapan Asisten (hanya di memori)
│   │   ├── update_notifier.dart          # updateProvider: cek, tunda, izin, unduh, & pasang update
│   │   ├── nav_notifier.dart             # MainTab & bottomNavIndexProvider: tab yang sedang dibuka
│   │   ├── sync_notifier.dart            # Notifier sinkronisasi cloud (Loading, Empty, Data, Error, Retry)
│   │   └── auto_sync_notifier.dart       # Sinkron otomatis (debounce, restore awal, conflict, retry)
│   │
│   ├── services/                         # Layanan eksternal, sistem perangkat, & logika statistik
│   │   ├── app_logger.dart               # AppLogger: log ke logcat + file berotasi, penangkap error tak tertangkap
│   │   ├── app_updater.dart              # AppUpdater: jembatan ke AppUpdater.kt (izin, periksa APK, pasang)
│   │   ├── secure_session_storage.dart   # Sesi login Supabase terenkripsi (Keystore) + migrasi dari SharedPreferences
│   │   ├── onboarding_store.dart         # Catatan panduan awal sudah selesai
│   │   ├── session_policy.dart           # Batas umur sesi/token: logout otomatis 7 hari setelah login
│   │   ├── analytics_service.dart        # AnalyticsService: statistik kebiasaan (per hari, konsistensi, hari terlewat, komparasi mingguan)
│   │   ├── assistant_service.dart        # AssistantService: jawaban, ringkasan, & saran Asisten dari data lokal
│   │   ├── auth_service.dart             # Pembungkus Supabase Auth (login, register, resetPassword, verifyRecoveryCode, updatePassword, pesan error)
│   │   └── notification_service.dart     # Singleton flutter_local_notifications & konfigurasi timezone
│   │
│   ├── theme/
│   │   ├── app_palette.dart              # AppPalette: semua warna tema terang & gelap (satu-satunya tempat kode warna)
│   │   └── app_theme.dart                # AppTheme & AppRadius: ThemeData terang/gelap, huruf, radius, gaya status bar
│   │
│   ├── utils/                            # Utilitas pembantu (perangkat keras & aturan input)
│   │   ├── camera_helper.dart            # Pengambilan & penyimpanan foto permanen (image_picker & path_provider)
│   │   ├── date_id.dart                  # DateId: nama hari/bulan Indonesia, kunci tanggal, geser hari yang aman DST
│   │   ├── habit_icon.dart               # Ikon rutinitas dari judul/kategorinya
│   │   ├── release_notes.dart            # releaseNotesText(): catatan rilis Markdown → teks biasa
│   │   ├── mood.dart                     # Pilihan suasana hati (nilai tersimpan, label, ikon)
│   │   ├── error_text.dart               # errorText(): pesan error ramah (tanpa "Exception: "), dipakai UI & repository
│   │   └── validators.dart               # Aturan input terpusat (nama, telepon, target, email, password, konfirmasi, kode OTP)
│   │
│   ├── screens/                          # Halaman antarmuka utama (Presentation Layer)
│   │   ├── analytics_screen.dart         # Halaman Analitik (kartu ringkasan, komparasi mingguan, terlewat per hari, konsistensi)
│   │   ├── assistant_screen.dart         # Halaman Asisten (pertanyaan, jawaban, saran yang membuka form Edit)
│   │   ├── log_viewer_screen.dart        # Halaman Log Aplikasi (lihat, salin, hapus log)
│   │   ├── reminder_screen.dart          # Halaman Pengingat (dibuka dari ikon lonceng Dashboard)
│   │   ├── login_screen.dart             # Halaman Login (/login; tekan lama logo → Log Aplikasi)
│   │   ├── register_screen.dart          # Halaman Registrasi akun baru + dialog verifikasi email (/register)
│   │   ├── forgot_password_screen.dart   # Halaman Lupa Password, kirim kode reset 6 digit (/forgot-password)
│   │   ├── verify_reset_code_screen.dart # Halaman Masukkan Kode (verifyOTP recovery & kirim ulang kode)
│   │   ├── update_password_screen.dart   # Halaman Password Baru setelah kode terverifikasi
│   │   ├── onboarding_screen.dart        # Panduan awal: 3 halaman fitur + 1 halaman preferensi
│   │   ├── main_screen.dart              # Kerangka navigasi (Tugas, Kalender, Analitik, Asisten, Milikku)
│   │   ├── dashboard_screen.dart         # Halaman utama: progres hari ini, kalender balok 3D, daftar kebiasaan, & Abadikan Momen
│   │   ├── calendar_screen.dart          # Halaman kalender riwayat check-in & galeri momen harian
│   │   ├── profile_screen.dart           # Halaman Milikku: pilihan tema, profil (loading, error+retry, kosong, form), pintasan
│   │   ├── sync_screen.dart              # Halaman Cloud Sync (status akun, Backup, Restore, & Logout)
│   │   └── template_screen.dart          # Halaman katalog templat kebiasaan siap pakai
│   │
│   └── widgets/                          # Komponen UI modular yang reusable
│       ├── blocks/                       # Balok 3D: block_calendar, block_geometry, week_blocks, block_check_button, block_figure
│       ├── month_grid.dart               # Kalender bulan/minggu di halaman Kalender (tiap tanggal = tombol dengan hasilnya)
│       ├── calendar_sheet.dart           # CalendarSheet: lembar kalender dari logo (Beranda & panduan)
│       ├── guide_motion.dart             # Gerak panduan awal: AppearIn, SheetDrop, SwapText, TapHint, BellSwing
│       ├── missed_days_chart.dart        # Grafik hari yang sering terlewat (Analitik & panduan)
│       ├── theme_mode_picker.dart        # Pilihan tema (panduan & Milikku)
│       ├── default_reminder_picker.dart  # Pilihan jam pengingat bawaan (panduan & Pengingat)
│       ├── page_parts.dart               # AppPanel, judul halaman, StateMessage, ShareBar
│       ├── habit_actions.dart            # deleteHabitWithUndo & showHabitMenu
│       ├── add_habit_bottom_sheet.dart   # Bottom sheet tambah kebiasaan & habit stacking
│       ├── edit_habit_bottom_sheet.dart  # Bottom sheet ubah/hapus kebiasaan
│       ├── reflection_bottom_sheet.dart  # Bottom sheet refleksi mood & mode istirahat
│       ├── habit_card.dart               # Kartu item kebiasaan harian (check-in / progres [+] untuk target > 1)
│       ├── habit_target_fields.dart      # Input Target harian & Satuan (dipakai form tambah & edit)
│       ├── habit_form_parts.dart         # habitInputDecoration, HabitFieldLabel, HabitSheetHeader (form tambah & edit)
│       ├── habit_sheet.dart              # showHabitFormSheet(): satu-satunya cara membuka sheet Tambah/Edit
│       ├── schedule_days_field.dart      # Pilihan jadwal hari Sen–Min + preset (dipakai form tambah & edit)
│       ├── update_sheet.dart             # Lembar update: catatan versi, izin, progres, pesan gagal
│       ├── app_snackbar.dart             # Helper SnackBar seragam (error merah / lainnya navy)
│       ├── auth_header.dart              # AuthPage, AuthHeader, SwingIn: kerangka & judul layar autentikasi
│       ├── auth_input_decoration.dart    # Gaya input bersama semua layar autentikasi
│       ├── profile_form.dart             # Form profil: input, validasi, loading simpan (memanggil ProfileNotifier.save)
│       └── primary_button.dart           # Tombol aksi utama + status loading (layar autentikasi, Profil, form Tambah/Edit/Refleksi)
│
├── android/app/src/main/AndroidManifest.xml  # intent-filter deep link io.supabase.rutinku://login-callback/ (link verifikasi)
├── android/app/src/main/kotlin/.../AppUpdater.kt  # Izin memasang, pemeriksaan APK, & PackageInstaller
├── android/app/src/main/res/raw/keep.xml     # Jaga ikon notifikasi dari R8 di build release
│
├── test/                                 # Pengujian otomatis (670 Unit & Widget Test)
│   ├── onboarding_test.dart              # Panduan awal: kapan muncul, navigasi, izin, preferensi, layar kecil
│   ├── guide_motion_test.dart            # Gerak panduan: kapan main, tidak diulang, berhenti sendiri, kurangi animasi
│   ├── habit_menu_test.dart              # Kartu ringkas & menu rutinitas, Beranda di layar pendek
│   ├── support/app_harness.dart          # Pembungkus tes: tema, jam tetap, repository asli tanpa notifikasi
│   ├── support/update_fakes.dart         # GitHub & sisi Android tiruan untuk test update
│   ├── update_model_test.dart            # Perbandingan versi, pilihan rilis, catatan rilis, APK yang tidak cocok
│   ├── update_repository_test.dart       # Cek rilis & unduhan: offline, putus, rusak, dibatalkan, pengalihan
│   ├── update_notifier_test.dart         # Alur update: cek otomatis, tunda, izin, unduh, pasang
│   ├── update_sheet_test.dart            # Lembar update, titik di Milikku, layar kecil & huruf besar
│   ├── update_config_test.dart           # Manifest, channel Kotlin, & kunci tanda tangan di Gradle/CI
│   ├── assistant_service_test.dart       # Asisten: topik, nama rutinitas, jawaban jujur, saran beserta buktinya
│   ├── assistant_screen_test.dart        # Layar Asisten: tanya, lanjutan, saran → form Edit → simpan, hapus percakapan
│   ├── block_calendar_test.dart          # Kalender balok: ketuk, tombol panah, pembaca layar, gerakan dikurangi
│   ├── theme_contrast_test.dart          # Kontras WCAG AA kedua tema dihitung dari palet
│   ├── theme_mode_test.dart              # Pilihan tema tersimpan & langsung berlaku
│   ├── date_id_test.dart                 # DateId & ikon rutinitas
│   ├── ui_overhaul_regression_test.dart  # Bug yang diperbaiki saat rombak tampilan (hitungan, menu, undo, kalender)
│   ├── app_logger_test.dart              # Unit test AppLogger (format, file, rotasi, stack trace, log Supabase, sensor level & email)
│   ├── log_viewer_screen_test.dart       # Widget test Log Aplikasi (tampil, salin, muat ulang, hapus dengan konfirmasi)
│   ├── analytics_service_test.dart       # Unit test AnalyticsService (data mock, tanggal acuan tetap, hitungan matematis)
│   ├── analytics_screen_test.dart        # Widget test layar Analitik (empty state, kartu, grafik, warna selisih)
│   ├── auth_service_test.dart            # Unit test AuthService (resetPassword, verifyRecoveryCode, updatePassword, pesan error) dengan mock GoTrueClient
│   ├── auth_screens_test.dart            # Widget test Lupa Password→Masukkan Kode→Password Baru, dialog verifikasi, & listener error auth
│   ├── session_policy_test.dart          # Batas umur sesi: logout otomatis setelah 7 hari (cold start & resume)
│   ├── refactor_guard_test.dart          # P9: penjaga anti-duplikasi & pemisahan tanggung jawab (membaca kode di lib/)
│   ├── ux_review_test.dart               # P8: layout adaptif, keyboard-safe, aksesibilitas (tap target 48dp, label), feedback aksi, sapaan Dashboard
│   ├── advanced_features_test.dart       # P7: kamera (tersimpan/batal/izin ditolak/gagal) & status izin notifikasi
│   ├── api_sync_test.dart                # Unit test Cloud Sync & validasi model (MockSyncRepository / mocktail)
│   ├── auto_sync_test.dart               # Unit & widget test sinkron otomatis (AutoSyncNotifier, kartu SyncScreen)
│   ├── sync_repository_test.dart         # P6: pemetaan respons Supabase (JSON valid/kosong/rusak, format baris), request tanpa login
│   ├── sync_screen_test.dart             # Widget test state UI SyncScreen
│   ├── bug_review_test.dart              # Rollback check-in bersamaan, target 1 dinaikkan, label balok minggu, teks status refleksi
│   ├── checkin_test.dart                 # Unit test CRUD, SharedPreferences, streak, mood, & habit stacking
│   ├── edge_cases_test.dart              # Widget/unit test validasi input, empty state, & izin notifikasi aman
│   ├── template_screen_test.dart         # Widget test alur pemilihan templat kebiasaan
│   ├── habit_title_guard_test.dart       # Unit test HabitNotifier menolak nama kebiasaan kosong/tak terlihat (issue #5)
│   ├── habit_card_overflow_test.dart     # Widget test HabitCard tidak overflow di layar sempit / huruf besar
│   ├── habit_model_test.dart             # Unit test HabitRecord & HabitModel (serialisasi, check-in, progres, streak, progres mingguan)
│   ├── habit_write_queue_test.dart       # Unit test antrian tulis HabitRepository: check-in cepat tidak saling menimpa (issue #6)
│   ├── network_error_test.dart           # Izin INTERNET di manifest release + pesan error jaringan & auth berbahasa Indonesia
│   ├── secure_storage_test.dart          # Sesi login terenkripsi, migrasi token lama, manifest tanpa backup (P12)
│   ├── persistence_test.dart             # P5: CRUD tetap tersimpan setelah aplikasi dibuka ulang (SharedPreferences)
│   ├── primary_button_test.dart          # Widget test PrimaryButton (teks, loading, nonaktif)
│   ├── project_review_test.dart          # Project review (P13): koreksi progres, pengingat setelah restore, habit stacking
│   ├── reminder_refresh_test.dart        # Pengingat disusun ulang setelah update & pindah zona, ID tetap, zona WIB/WITA/WIT
│   ├── reminder_screen_test.dart         # Widget test halaman Pengingat (urutan, status, form edit, izin, lonceng Dashboard)
│   ├── reminder_skip_completed_test.dart # Unit test pengingat dilewati hari ini setelah rutinitas selesai, diliburkan, atau dilewati (issue #7)
│   ├── schedule_days_test.dart           # Jadwal per hari: model, streak, progres, analitik, alarm mingguan, form, kartu, Dashboard
│   ├── today_notifier_test.dart          # Unit & widget test todayProvider (pergantian hari 00:00 & resume, streak putus) (issue #4)
│   ├── validators_test.dart              # Unit test aturan input terpusat (nama, telepon, target, email, password)
│   ├── profile_form_test.dart            # Widget test ProfileForm (validasi, loading, sukses, error) dengan FakeProfileRepository
│   ├── state_management_test.dart        # P4: enam kondisi UI fitur Kebiasaan & Profil (loading, data, kosong, error+retry, validasi, submit)
│   ├── progressive_habit_test.dart       # Unit test Progressive Habit (model, repository, notifier, toggle)
│   ├── progressive_habit_ui_test.dart    # Widget test HabitCard [+] & form Target/Satuan
│   └── widget_test.dart                  # Widget test Dashboard loading, empty state, & validasi form
│
└── pubspec.yaml                          # Konfigurasi dependensi package Flutter
```

## 10. Konfigurasi Supabase Dashboard & Deep Link

Sebagian perilaku autentikasi diatur di **Supabase Dashboard**, bukan di kode. Pengaturan berikut **wajib** dan harus selaras dengan aplikasi:

| Tempat | Nilai | Keterangan |
|---|---|---|
| **Authentication → Email Templates → Reset password** | Isi email memakai `{{ .Token }}` (kode OTP 6 digit) dan **tanpa** `{{ .ConfirmationURL }}` | Wajib agar email reset berisi kode, bukan link. Jika link ikut terkirim dan dipindai sistem keamanan email, token (dan kodenya) ikut hangus. |
| Panjang kode OTP email (Supabase) ↔ `Validators.otpLength` | `6` | Kolom kode di aplikasi hanya menerima tepat 6 digit. |
| **Authentication → URL Configuration → Site URL** (disarankan juga di *Redirect URLs*) | `io.supabase.rutinku://login-callback/` | Tujuan link **verifikasi pendaftaran**; harus sama dengan `intent-filter` di bawah. |
| `android/app/src/main/AndroidManifest.xml` | `<data android:scheme="io.supabase.rutinku" android:host="login-callback"/>` | `intent-filter` (`VIEW`, `DEFAULT`, `BROWSABLE`) di MainActivity agar Android membuka aplikasi saat link diketuk. |

Catatan operasional:
* Supabase memakai alur **PKCE** untuk link: kode verifikasi disimpan di perangkat yang meminta, sehingga link verifikasi harus dibuka di HP yang sama.
* Layanan email **bawaan** Supabase dibatasi **2 email per jam** dan hanya mengirim ke alamat anggota tim project; untuk produksi gunakan SMTP sendiri.
* Diagnosis cepat di perangkat Android: `adb logcat | grep supabase` menampilkan baris seperti `Notifying exception AuthException(... otp_expired ...)` bila link/kode ditolak Supabase.
* Jika skema deep link diganti, ubah AndroidManifest dan Site URL sekaligus.
