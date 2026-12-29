# RutinKu - Mobile Habit Tracker App 🚀

[![Flutter CI/CD](https://github.com/Hengkylin/Rutinku/actions/workflows/flutter-ci.yml/badge.svg)](https://github.com/Hengkylin/Rutinku/actions/workflows/flutter-ci.yml)

## Deskripsi Masalah
Banyak orang kesulitan mempertahankan konsistensi saat mencoba membangun kebiasaan baru. Kegagalan ini sering terjadi karena mereka tidak memiliki alat pencatat progres yang praktis dan tidak adanya dorongan visual (seperti *streak* maupun dokumentasi momen) untuk memotivasi mereka secara harian. Selain itu, pengguna sering kali lupa membuka aplikasi jika tidak diingatkan, dan pencatatan yang hanya tersimpan di memori internal *smartphone* rawan hilang jika berganti perangkat tanpa fitur pencadangan *cloud*.

## Profil Target Pengguna
- **Individu dengan Mobilitas Tinggi:** Pelajar, mahasiswa, dan pekerja yang selalu membawa *smartphone* setiap hari.
- **Pemula dalam Produktivitas:** Siapa saja yang ingin membangun rutinitas positif baru dan membutuhkan aplikasi pengingat otomatis dengan dukungan penyimpanan lokal yang responsif sekaligus pencadangan data aman di *cloud*.
- **Contoh skenario:** mahasiswa yang ingin rutin minum 8 gelas air, membaca 10 halaman, dan olahraga tiga kali seminggu; ia butuh pengingat pada jam tertentu, cara cepat mencatat progres dari HP, dan data yang tetap ada saat berganti HP.

## Manfaat Aplikasi
- **Meningkatkan Konsistensi:** Memberikan motivasi visual berupa perhitungan *streak* (hari berturut-turut) dan jurnal foto harian yang mendorong pengguna agar tidak memutus rantai rutinitas.
- **Pengingat Aktif:** Mencegah pengguna lupa melakukan kebiasaan berkat adanya notifikasi terjadwal otomatis yang muncul langsung di layar Android mereka sesuai zona waktu perangkat.
- **Data Aman & Fleksibel:** Menyimpan aktivitas harian secara instan di perangkat (`SharedPreferences`), menyinkronkannya otomatis ke *cloud* (**Supabase Auth** + **PostgreSQL JSONB**) sehingga data kembali saat login di HP lain, dan menjaga privasi: sesi login dienkripsi dan data tiap akun dipisahkan.

## Daftar Fitur Inti

Fitur 1–7 mencakup delapan fitur inti MVP yang selesai pada Pertemuan 7 (penyimpanan lokal termasuk di fitur 2; lihat [checklist MVP](checklist_mvp.md)). Fitur 8–16 ditambahkan setelah MVP.

1. **Autentikasi Penuh (Supabase Auth):** Alur akun lengkap dari daftar hingga pemulihan password:
   - **Login** (`/login`) dengan email & password.
   - **Register + Verifikasi Email** (`/register`): setelah mendaftar, pengguna tidak langsung masuk ke Beranda, melainkan mendapat dialog *"Silakan cek email Anda untuk verifikasi"* lalu diarahkan ke Login.
   - **Lupa Password** (`/forgot-password`): mengirim **kode 6 digit** ke email terdaftar (bukan link, sehingga tidak bisa "terpakai" lebih dulu oleh pemindai keamanan email).
   - **Reset Password dengan Kode OTP**: pengguna memasukkan kode di layar **Masukkan Kode** (bisa **kirim ulang kode**), lalu membuat **Password Baru** dan kembali ke Beranda setelah berhasil.
   - Link **verifikasi pendaftaran** di email membuka aplikasi lewat *deep link* `io.supabase.rutinku://login-callback/`; jika link sudah kedaluwarsa, aplikasi menampilkan pesan yang jelas.
2. **Manajemen Kebiasaan (CRUD), Templat, & *Habit Stacking*:** Fitur untuk menambah, membaca, mengedit, dan menghapus (beserta *undo*) kebiasaan yang disimpan secara persisten di penyimpanan lokal (`SharedPreferences`). Setiap kebiasaan bisa dijadwalkan **setiap hari** atau **hari tertentu** (mis. Sen/Rab/Jum, hari kerja, akhir pekan).
3. **Cloud Sync Supabase (Backup, Fetch, & Restore JSONB):** Sinkronisasi data kebiasaan ke tabel PostgreSQL `user_data` di Supabase. **Sinkron otomatis** mengirim perubahan beberapa detik setelah data berubah, memulihkan data saat login di HP kosong, mengambil perubahan dari HP lain, meminta pilihan pengguna bila data HP dan *cloud* sama-sama berubah, dan mencoba ulang saat offline; *Backup*/*Restore* manual tetap tersedia.
4. **Sistem *Daily Check-in*, Refleksi Mood, & Kalkulasi *Streak*:** Tombol responsif (*Optimistic UI*) untuk menandai kebiasaan selesai, mencatat suasana hati atau hari istirahat (*recovery mode*), serta menghitung *streak* secara akurat.
5. **Kamera / *Visual Habit Journal* ("Abadikan Momen"):** Fitur dokumentasi foto menggunakan kamera perangkat (`image_picker` & `path_provider`) untuk menyimpan bukti dan kenangan penyelesaian kebiasaan harian yang terintegrasi dengan riwayat kalender.
6. **Android *Local Push Notifications*:** Sistem pengingat terjadwal (`flutter_local_notifications` & `timezone`) yang memunculkan notifikasi pada jam tertentu meskipun aplikasi sedang tertutup (*background*), hanya pada hari yang dijadwalkan, dan tidak muncul lagi jika kebiasaan hari itu sudah selesai. Ikon lonceng membuka halaman **Pengingat** berisi daftar jadwal dan status hari ini.
7. **Kalender & Ringkasan Riwayat Kebiasaan:** Beranda menampilkan 28 hari terakhir sebagai **kalender balok 3D** yang bisa diputar: makin tinggi balok, makin banyak rutinitas yang selesai hari itu. Halaman **Kalender** menunjukkan hasil tiap tanggal, dan mengetuk tanggal membuka *check-in*, catatan refleksi, serta foto momennya.
8. **Profil Pengguna:** Halaman profil (tab **Milikku** / `/profile`) yang menampilkan email akun serta form ubah **nama** (wajib, minimal 3 karakter) dan **nomor telepon** (opsional, angka minimal 10 digit). Profil dimuat dari dan disimpan ke tabel Supabase `users` (state dikelola Riverpod: loading, kosong, error + coba lagi, simpan).
9. ***Progressive Habit Tracking* (Target Angka Harian):** Kebiasaan dapat diberi **target harian** dan **satuan** (mis. 8 gelas, 30 menit, 10 halaman). Kartu kebiasaan menampilkan progres (mis. `3 / 8 gelas`) dengan tombol **[+]** untuk menambah 1; begitu target tercapai, tombol berganti menjadi centang toska dan *streak* ikut dihitung. Salah tekan bisa dikoreksi: ketuk centang toska atau tekan lama [+] untuk mengurangi 1.
10. ***Habit Analytics* (Tab Analitik):** Evaluasi kebiasaan berbasis data riwayat (*Exploratory Data Analysis*): kartu **Kebiasaan Paling Konsisten** (persentase selesai tertinggi dalam 30 hari), kartu **Hari Sering Terlewat** (hari dengan kegagalan terbanyak dalam 4 minggu), **grafik batang** (`fl_chart`) yang membandingkan minggu ini dengan minggu lalu beserta selisih persentasenya (hijau jika naik, merah jika turun), jumlah terlewat per hari, dan konsistensi tiap rutinitas.
11. **Log Aplikasi (Diagnostik):** Kejadian penting dan error dicatat ke logcat dan ke file di perangkat (juga pada APK release). Log dapat dilihat, disalin, dan dihapus dari **Milikku → Log Aplikasi** (atau tekan lama logo di halaman Login) untuk dikirim ke pengembang saat melaporkan masalah; password, kode OTP, dan token tidak pernah dicatat.
12. **Keamanan & Privasi Data:** Sesi login (token Supabase) disimpan terenkripsi dengan Android Keystore, data aplikasi tidak ikut backup Android atau pindah HP, dan data rutinitas dipisahkan per akun sehingga rutinitas satu akun tidak tampil maupun ter-*backup* ke akun lain di HP yang sama.
13. **Asisten Rutinitas:** Tab percakapan yang merangkum minggu ini, menunjukkan rutinitas yang perlu perhatian, dan memberi saran beserta buktinya (mis. *"Jumat terlewat 4 dari 4 kali"*). Analisis berjalan di perangkat dari catatan pengguna sendiri: gratis, bisa tanpa internet, dan data tidak dikirim ke mana pun. Saran membuka form Edit yang sudah terisi; tidak ada yang berubah sebelum disimpan. Asisten hanya menjawab seputar rutinitas.
14. **Tema Terang & Gelap:** Pilihan **Sistem / Terang / Gelap** di tab **Milikku**. Pilihan tersimpan dan berlaku sejak layar pertama.
15. **Update dari Dalam Aplikasi:** Saat ada rilis stabil yang lebih baru di GitHub Releases, aplikasi menampilkan nomor versi, ukuran, dan catatan perubahannya. Pengguna bisa mengunduh dengan progres lalu memasangnya lewat dialog konfirmasi Android, menundanya, atau mengecek sendiri di **Milikku → Update Aplikasi**. Berkas hanya diunduh lewat HTTPS dari repo ini dan diperiksa (sidik jari SHA-256, identitas aplikasi, versi, tanda tangan) sebelum dipasang; rutinitas dan sesi login tetap utuh.
16. **Panduan Awal & Preferensi:** Saat pertama dibuka, empat halaman singkat mengenalkan fitur (termasuk peragaan check-in yang bisa dicoba) lalu mengatur tema, izin notifikasi, dan jam pengingat bawaan. Bisa dilewati, dan bisa dibuka lagi dari **Milikku → Panduan Aplikasi**.

## Fitur yang Tidak Dikerjakan
1. **Pembuatan API Backend Kustom dari Nol:** Aplikasi tidak membangun server *backend* mandiri (seperti Node.js/Express) atau *Remote Push Notification Server*, melainkan memanfaatkan layanan BaaS **Supabase** (Auth & PostgreSQL JSONB) dan *Local Notifications* agar pengembangan lebih fokus dan andal.
2. **Kompatibilitas Khusus iOS:** Konfigurasi izin dan *Local Notification* difokuskan terlebih dahulu untuk ekosistem Android.
3. **Integrasi Perangkat Keras Eksternal:** Belum mencakup sinkronisasi dengan *Smartwatch* atau *Fitness Tracker*.
4. **Fitur Jejaring Sosial:** Tidak mencakup *leaderboard* publik antar pengguna atau pembagian otomatis ke media sosial.
5. **Rilis di Google Play Store:** APK dibagikan lewat GitHub Releases dan diperbarui dari dalam aplikasi. `applicationId`-nya masih bawaan dan izin memasang aplikasi dibatasi Google Play, sehingga belum memenuhi syarat Play Store.
6. **Sinkronisasi *Real-time* Multi-Perangkat:** Sinkronisasi berupa *snapshot* (seluruh data satu akun sekaligus), bukan penggabungan perubahan dari dua HP yang dipakai bersamaan; bila keduanya sama-sama berubah, pengguna memilih data mana yang dipakai.

## Kriteria Aplikasi Dinyatakan Berhasil
1. **Fungsi Autentikasi Berjalan:** Pengguna dapat mendaftar akun baru dan memverifikasi email, melakukan *login*, meminta kode *reset password* 6 digit lewat email, memasukkan kode tersebut di aplikasi untuk membuat password baru, serta memperoleh sesi akses yang terisolasi untuk data akun miliknya sendiri melalui Supabase Auth.
2. **Persistensi Lokal & Sinkronisasi Cloud Sukses:** Data kebiasaan tersimpan utuh di perangkat meskipun aplikasi ditutup; perubahan terkirim otomatis ke Supabase dalam hitungan detik saat online; dan setelah *Clear storage* atau login di HP Android lain, seluruh kebiasaan beserta pengingatnya kembali tanpa input ulang.
3. **Notifikasi *Background* & Kamera Berfungsi Aman:** Pengingat lokal muncul sesuai jadwal yang ditentukan pengguna dan fitur *"Abadikan Momen"* berhasil menyimpan foto jurnal kebiasaan tanpa menyebabkan *crash* meskipun izin perangkat ditolak atau aksi dibatalkan.
4. **Keamanan & Privasi:** Token login tidak tersimpan sebagai teks biasa di perangkat, `ALLOW_BACKUP` tidak aktif pada aplikasi terpasang, dan login dengan akun lain di HP yang sama tidak menampilkan rutinitas akun sebelumnya.
5. **Akurasi Logika Waktu & Pengujian Terverifikasi:** Perhitungan *streak* bertambah saat *check-in*, mendukung toleransi hari berjalan serta mode istirahat, dan seluruh **670 Unit & Widget Test** lulus 100% (`flutter test` & `flutter analyze` bersih tanpa isu).

## Alur Branch & CI/CD

| Branch | Fungsi |
| --- | --- |
| `main` / `v1.0` | Rilis yang sudah OK |
| `v1.0_dev` | Fitur & perbaikan bug yang sedang diuji; setiap push yang lolos semua unit test otomatis di-build dan di-deploy ke pre-release **dev-latest** |
| `v1.1` | Rilis berikutnya dari `v1.0_dev` (tag `v1.1.0`, `v1.1.1`, `v1.2.0`, `v1.3.0`, `v1.3.1`); `v1.4.0`, `v1.5.0`, `v1.5.1`, dan `v1.5.2` diterbitkan langsung dari `v1.0_dev` |

APK rilis ditandatangani dengan satu kunci tetap dari GitHub Secrets supaya bisa dipasang di atas versi sebelumnya. APK yang terbit sebelum kunci ini dipakai (`v1.3.1` ke bawah) harus dihapus dulu sekali; cadangkan datanya lewat Cloud Sync. Langkahnya ada di [HowToRun bagian 7](HowToRun.md#7-build-apk-release-candidate).

Jika ada unit test yang gagal, GitHub Actions membatalkan build dan deploy sehingga versi Live tetap aman. Detail dan bukti pengujian: [Dokumentasi P11](docs/Dokumentasi_P11_Branching_CICD.md).

## Lisensi

Proyek ini dirilis di bawah [Lisensi MIT](LICENSE) © 2026 Hengkylin. Kode boleh dipakai, diubah, dan didistribusikan ulang selama pemberitahuan hak cipta dan lisensi tetap dicantumkan.
