# Dokumentasi Pertemuan 7 — MVP Lengkap & Advanced Feature (RutinKu)

> `checklist_mvp.md` adalah catatan MVP per 30 Oktober 2026 (41 tes). Dokumen ini menjelaskan kondisi terbaru dan menjawab pertanyaan reviewer.

## Jawaban untuk Reviewer

**Ya — tiga advanced feature diimplementasikan dalam kode dan diuji: Autentikasi, Notifikasi, dan Kamera.**

| Advanced feature | Posisi kode | Manfaat bagi pengguna | Izin / pembatalan / error | Bukti tes |
| --- | --- | --- | --- | --- |
| **Autentikasi (Supabase Auth)** | `lib/services/auth_service.dart`; layar `login_screen.dart`, `register_screen.dart`, `forgot_password_screen.dart`, `verify_reset_code_screen.dart`, `update_password_screen.dart`; sesi terenkripsi `services/secure_session_storage.dart` | Data rutinitas terikat ke akun sendiri, bisa dipulihkan di HP lain, dan aman dari pengguna lain di HP yang sama | Validasi email/password/kode OTP; error jaringan → pesan ramah; link kedaluwarsa → pesan jelas; tombol loading tidak bisa ditekan dua kali | `auth_service_test.dart`, `auth_screens_test.dart`, `network_error_test.dart`, `secure_storage_test.dart` |
| **Notifikasi lokal** | `lib/services/notification_service.dart` (alarm harian & mingguan, `flutter_local_notifications` + `timezone`); dijadwalkan oleh `HabitRepository`; halaman `screens/reminder_screen.dart` | Pengguna diingatkan pada jam yang dipilih, hanya di hari terjadwal, dan tidak diganggu lagi jika rutinitas hari itu sudah selesai | Izin diminta saat start; tombol **Periksa izin notifikasi** kini menampilkan status: aktif (hijau) / **ditolak (merah + petunjuk Pengaturan)**; semua panggilan plugin dibungkus `try-catch` | `reminder_screen_test.dart`, `reminder_skip_completed_test.dart`, `schedule_days_test.dart`, `edge_cases_test.dart`, `advanced_features_test.dart` |
| **Kamera ("Abadikan Momen")** | `lib/utils/camera_helper.dart` (`image_picker` + `path_provider`); dipanggil dari ikon kamera di `HabitCard` → `DashboardScreen._captureMoment`; foto tampil di `CalendarScreen` | Bukti & kenangan visual saat rutinitas selesai, memotivasi untuk menjaga konsistensi | `CameraHelper.capture()` membedakan **tersimpan / dibatalkan / izin ditolak / gagal** dan tidak pernah *crash*; foto yang hilang (mis. setelah restore di HP lain) diganti ikon | `advanced_features_test.dart` |

## Perbaikan dari Review P7

1. **Kamera — izin ditolak tidak memberi tahu apa pun.** Sebelumnya `CameraHelper.takePicture()` mengembalikan `null` untuk batal, izin ditolak, maupun error, sehingga saat izin kamera ditolak tidak terjadi apa-apa di layar. Sekarang `CameraHelper.capture()` mengembalikan `CaptureResult`:
   * tersimpan → SnackBar hijau "Momen untuk "…" berhasil diabadikan! 📸";
   * dibatalkan → SnackBar netral "Pengambilan foto dibatalkan.";
   * izin ditolak → SnackBar merah "Izin kamera ditolak. Aktifkan di Pengaturan HP → Aplikasi → RutinKu → Izin → Kamera.";
   * gagal lain → SnackBar merah "Gagal mengambil foto momen. Coba lagi." (detail di Log Aplikasi).
2. **Notifikasi — status izin tidak terlihat.** `NotificationService.requestPermission()` sekarang mengembalikan status izin (`areNotificationsEnabled`), dan halaman Pengingat menampilkan apakah izin aktif atau ditolak.

## Fitur Inti MVP

| Kebutuhan | Implementasi |
| --- | --- |
| Navigasi | `MainScreen` (bottom navigation Tugas / Kalender / Analitik / Milikku), `AppRoutes` (login, daftar, lupa password), push ke Cloud Sync, Pengingat, Templat, Log Aplikasi |
| Form & validasi | Tambah/Edit rutinitas, Refleksi, Profil, 5 layar autentikasi; semua aturan di `lib/utils/validators.dart` |
| Penyimpanan data | Lokal: `SharedPreferences` (`HabitRepository`); Cloud: Supabase `user_data` & `users`; sesi: `flutter_secure_storage` |
| Loading / empty / error | Dashboard, Kalender, Analitik, Cloud Sync, Profil (error + **Coba Lagi**) |

## Hasil

| Pemeriksaan | Hasil |
| --- | --- |
| `flutter analyze` | No issues found! (ran in 10.2s) |
| `flutter test` | 00:16 +336: All tests passed! (termasuk 7 tes baru di `advanced_features_test.dart`) |

## Demo

1. **Autentikasi:** daftar → cek email → login; Lupa Password → kode 6 digit → password baru.
2. **Notifikasi:** buat rutinitas dengan pengingat 2 menit lagi → tutup aplikasi → notifikasi muncul. Matikan izin notifikasi di Pengaturan → Pengingat → **Periksa izin notifikasi** → SnackBar merah.
3. **Kamera:** ketuk ikon kamera di kartu → foto → SnackBar hijau & ikon kamera hijau → Kalender menampilkan foto. Ulangi lalu tekan kembali tanpa memotret → "Pengambilan foto dibatalkan.". Cabut izin kamera di Pengaturan → ketuk ikon kamera → tolak → SnackBar merah.

### Bukti di HP (11 Desember 2026, build debug)

| Kamera — izin ditolak | Notifikasi — izin ditolak |
| --- | --- |
| ![Izin kamera ditolak](gambar_dokumentasi-p7/kamera_izin_ditolak.jpg) | ![Izin notifikasi ditolak](gambar_dokumentasi-p7/notifikasi_izin_ditolak.jpg) |
| Ketuk ikon kamera di kartu lalu tolak izin → SnackBar merah berisi petunjuk ke Pengaturan, aplikasi tidak *crash*. | Halaman Pengingat → **Periksa izin notifikasi** saat notifikasi RutinKu dimatikan → SnackBar merah berisi petunjuk ke Pengaturan. |

[link video demo]
