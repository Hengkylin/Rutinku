# RutinKu v1.4.0: tampilan baru dan update dari dalam aplikasi

**Tanggal:** 29 Desember 2026 · **Versi:** `1.4.0+17` · **Sebelumnya:** v1.3.1
**Unduh:** `RutinKu-v1.4.0.apk` di halaman Releases.

Ini rilis pertama yang memakai kunci tanda tangan tetap. APK `v1.3.1` ke bawah harus dihapus dulu sekali (langkahnya di `HowToRun.md` bagian 7); rilis berikutnya bisa dipasang langsung di atasnya.

## Catatan untuk pengguna

Teks ini yang tampil di halaman Releases dan di lembar update aplikasi.

### Baru
- Update langsung dari aplikasi: unduh dan pasang versi baru tanpa mencari berkasnya sendiri. Cek kapan saja di Milikku, Update Aplikasi.
- Kalender balok 3D di Beranda: 28 hari terakhir yang bisa diputar. Makin tinggi baloknya, makin banyak rutinitas yang selesai.
- Tab Asisten: rangkuman minggu dan saran dari catatanmu sendiri, dihitung di HP tanpa internet.
- Tema terang, gelap, atau mengikuti sistem.

### Perbaikan
- Data dari satu HP tidak lagi menimpa perubahan dari HP lain. Kalau keduanya berubah, kamu yang memilih.
- Check-in yang gagal disimpan tidak lagi menghilangkan check-in lain dari layar.
- Mengubah target dari 1 menjadi angka lain tidak lagi menghapus hari beruntun.
- Pengingat tidak lagi berbunyi untuk rutinitas yang sedang diliburkan.
- Persentase tidak lagi menghitung hari libur dan hari sebelum rutinitas dibuat.

### Kalau Android menolak memasang
Ini terjadi sekali saja bila RutinKu di HP-mu dipasang dari APK lama. Buka Cloud Sync dan tekan Backup, hapus RutinKu, pasang versi ini dari GitHub, lalu login. Rutinitasmu kembali, tetapi foto momen di HP itu ikut terhapus.

## Untuk pengembang
- Sidik jari SHA-256 sertifikat rilis, yang harus sama di semua rilis berikutnya: `9f66b6cb3aace49ce4b7295c7401a34e5e7806dc2882a39a88611c7163940ec2`.
- `flutter analyze` tanpa isu, `flutter test` 590 lulus.
- Di HP Android sudah dicoba: memasang `dev-latest` bertanda tangan kunci tetap, data kembali dari cloud, dan cek update saat sudah versi terbaru. Mengunduh dan memasang update baru bisa diuji setelah rilis ini terbit (`docs/Uji_Update_Aplikasi.md`).
