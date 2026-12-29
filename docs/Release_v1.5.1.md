# RutinKu v1.5.1: panduan awal yang bergerak

**Tanggal:** 29 Desember 2026 · **Versi:** `1.5.1+19` · **Sebelumnya:** v1.5.0
**Pasang:** dari dalam aplikasi v1.4.0 atau lebih baru (**Milikku → Update Aplikasi**), atau `RutinKu-v1.5.1.apk` di halaman Releases.

## Catatan untuk pengguna

### Baru
- Panduan Aplikasi sekarang bergerak: kalendernya jatuh dari cincin, baloknya tumbuh, dan papannya bergelombang saat hari ini penuh.
- Halaman "Lihat polanya" memperlihatkan contoh hari yang paling sering terlewat.
- Penanda kecil menunjukkan tombol dan kartu yang bisa dicoba.
- Sudah pernah membuka panduannya? Buka lagi di Milikku, Panduan Aplikasi.

### Diperbaiki
- Balok di Beranda seharusnya tumbuh saat aplikasi dibuka, tetapi langsung diam. Sekarang animasinya berjalan.
- Tombol "Kembali" di panduan tidak lagi terpotong di tengah kata saat huruf sistem besar.

## Untuk pengembang
- `flutter analyze` tanpa isu, `flutter test` 653 lulus.
- Semua gerak berhenti sendiri dan mati jika "Kurangi animasi" aktif di sistem.
- Gerak diperiksa dari rekaman bingkai widget asli pada HP biasa, HP kecil, huruf besar, dan HP mendatar. Belum dicoba di HP Android sebelum rilis.
- Data dan kunci penyimpanan tidak berubah.
