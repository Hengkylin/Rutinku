# RutinKu v1.3.0 — Rilis Final

**Tanggal:** Desember 2026 · **Versi:** `1.3.0+13` · **Sebelumnya:** v1.2.0
**Unduh:** `RutinKu-v1.3.0.apk` di halaman Releases (Android 8.0+; izinkan *instal dari sumber tidak dikenal*). Jika HP masih berisi versi lama dari sumber lain (laptop / `dev-latest`), uninstall dulu.

## Yang baru

**Fitur**
- **Logout otomatis 7 hari (sistem token):** sesi login dibatasi 7 hari sejak login; setelah itu token dihapus dan pengguna diminta login ulang.
- **Logo & ikon aplikasi baru:** ikon launcher (termasuk ikon adaptif Android 8+), logo di halaman Login, dan ikon notifikasi putih tersendiri.
- **Profil dari Supabase:** profil dimuat dari tabel `users` dengan status loading, kosong, error dan tombol **Coba Lagi**.
- **Sapaan dinamis:** Dashboard menyapa sesuai jam (pagi/siang/sore/malam) dengan nama profil akun yang login.
- **Layout adaptif:** di HP landscape dan tablet, navigasi pindah ke samping, Dashboard dan Kalender tampil dua panel.
- **Koreksi progres:** salah tekan [+] bisa dikurangi (ketuk centang hijau atau tekan lama [+]).

**Perbaikan bug**
- Izin kamera ditolak kini memberi pesan jelas (sebelumnya tidak ada tanggapan).
- Halaman Pengingat menunjukkan apakah izin notifikasi aktif atau ditolak.
- Check-in yang gagal disimpan kini memberi pesan merah (sebelumnya kembali diam-diam).
- Konfirmasi setelah tambah/edit rutinitas; refleksi punya status loading dan pesan gagal.
- Overflow tampilan di landscape dan huruf sistem besar diperbaiki (Dashboard, Kalender, kartu progresif).
- Pesan error tidak lagi menampilkan teks teknis ("Exception: …", URL server).
- Nama profil akun sebelumnya tidak lagi terlihat setelah ganti akun.
- Pengingat dijadwalkan ulang setelah restore/ganti akun; pilihan habit stacking tidak bisa melingkar.
- Waktu `updated_at` backup cloud kini ikut diperbarui.

**Aksesibilitas & kualitas kode**
- Semua tombol ≥ 48×48 dp dan tombol ikon berlabel untuk TalkBack.
- Refactor anti-duplikasi: `errorText`, bagian form bersama, `showHabitFormSheet`, palet `AppColors`; dijaga oleh tes penjaga.

## Pengujian
- `flutter analyze`: tanpa isu.
- `flutter test`: semua unit & widget test lulus (lihat ringkasan di run GitHub Actions untuk tag ini).
- Uji di HP Android: check-in, izin kamera/notifikasi ditolak, landscape, keyboard, logout otomatis, ganti akun.

## Catatan
- APK ditandatangani *debug key* (cukup untuk penguji, belum untuk Google Play).
- Detail per pertemuan: folder `docs/`.
