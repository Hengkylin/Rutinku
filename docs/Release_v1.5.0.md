# RutinKu v1.5.0: tampilan mengikuti logo dan panduan awal

**Tanggal:** 29 Desember 2026 · **Versi:** `1.5.0+18` · **Sebelumnya:** v1.4.0
**Pasang:** dari dalam aplikasi v1.4.0 (**Milikku → Update Aplikasi**), atau `RutinKu-v1.5.0.apk` di halaman Releases.

## Catatan untuk pengguna

### Baru
- Tampilan baru yang mengikuti logo RutinKu: ungu, navy, dan toska untuk yang sudah selesai.
- Panduan singkat saat aplikasi dibuka: kenali fiturnya, lalu atur tema, notifikasi, dan jam pengingat. Bisa dibuka lagi di Milikku, Panduan Aplikasi.
- Jam pengingat bawaan untuk rutinitas baru, supaya tidak perlu mengisinya setiap kali.
- Kartu rutinitas lebih ringkas, jadi lebih banyak yang terlihat sekaligus.

### Berubah
- Ketuk kartu untuk membuka foto momen, edit, refleksi, dan balok 7 hari terakhir.
- Tombol tambah pindah ke samping judul "Kebiasaan hari ini", jadi tidak lagi menutupi tombol check-in.
- Rutinitas yang belum selesai sekarang berupa petak kosong. Centang hanya berarti selesai.

## Untuk pengembang
- `flutter analyze` tanpa isu, `flutter test` 638 lulus.
- Tampilan diperiksa dari hasil render widget asli di kedua tema, pada HP kecil, HP mendatar, tablet, dan huruf besar. Belum dicoba di HP Android sebelum rilis.
- Format data rutinitas tidak berubah. Kunci baru di HP: `rutinku_onboarding_done` dan `rutinku_default_reminder`.
