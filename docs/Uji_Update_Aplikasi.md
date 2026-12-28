# Uji Update dari Dalam Aplikasi (HP Android)

`flutter test` memakai server dan pemasang tiruan. Yang hanya bisa dipastikan di HP adalah sisi Android: halaman izin, dialog pemasangan, dan data yang tetap utuh setelah update.

## Persiapan

1. Secrets kunci rilis sudah diisi (`HowToRun.md` bagian 7), dan fitur ini sudah masuk `v1.0_dev`.
2. Buka halaman run GitHub Actions terakhir di `v1.0_dev`. Di ringkasannya, bagian **Tanda tangan APK** harus berisi `CN=RutinKu`, bukan `CN=Android Debug`. Catat **SHA-256 digest**-nya.
3. Di HP yang masih memakai APK lama: buka **Cloud Sync**, tekan **Backup Data Lokal ke Cloud**, tunggu pesan berhasil, lalu hapus RutinKu. Ini hanya perlu sekali.
4. Pasang APK `dev-latest` dan login. Rutinitas kembali dari cloud. Tambahkan satu rutinitas dengan pengingat dan satu check-in sebagai penanda.
5. Naikkan versi di `pubspec.yaml`, mis. `1.4.0+17`, lalu terbitkan tag `v1.4.0`. Versi `dev-latest` yang terpasang (1.3.1) lebih rendah, jadi rilis ini akan ditawarkan.

## Alur utama

| No | Langkah | Hasil yang benar |
|---|---|---|
| 1 | Tutup aplikasi, buka lagi saat online | Tab Tugas langsung bisa dipakai; beberapa saat kemudian muncul "RutinKu 1.4.0 tersedia" beserta catatan perubahannya |
| 2 | Tekan **Nanti** | Lembar tertutup, tab Milikku bertitik kuning, dan baris **Update Aplikasi** bertuliskan "Versi 1.4.0 tersedia" |
| 3 | Tutup lalu buka lagi aplikasi | Lembar tidak muncul lagi (ditunda 3 hari), titiknya tetap ada |
| 4 | **Milikku → Update Aplikasi → Update sekarang** | Muncul penjelasan izin (hanya sekali, Android 8 ke atas) |
| 5 | **Buka pengaturan izin**, nyalakan "Izinkan dari sumber ini", lalu kembali | Unduhan mulai sendiri. Di sebagian HP (Android 11 ke atas) RutinKu tertutup saat izin dinyalakan; buka lagi lalu tekan **Update sekarang** |
| 6 | Tunggu unduhan | Persen dan ukuran bertambah, lalu "Memeriksa berkas", lalu dialog pemasangan Android |
| 7 | Tekan **Batal** di dialog Android | "Pemasangan dibatalkan"; tombol **Pasang** membuka dialog lagi tanpa mengunduh ulang |
| 8 | Tekan **Update** di dialog Android, lalu buka RutinKu | Milikku menampilkan "Versi 1.4.0 terpasang", titik kuning hilang |
| 9 | Periksa data | Masih login; rutinitas, streak, mood, foto momen, dan tema tidak berubah |
| 10 | Tunggu jam pengingat rutinitas penanda | Notifikasi tetap muncul setelah update |

## Keadaan gagal

| No | Langkah | Hasil yang benar |
|---|---|---|
| 11 | Mode pesawat, tutup lalu buka aplikasi | Aplikasi terbuka seperti biasa tanpa pesan gagal |
| 12 | Mode pesawat dengan versi terbaru terpasang, buka **Update Aplikasi** | "Tidak ada koneksi internet" dan tombol **Coba lagi** |
| 13 | Matikan internet saat unduhan berjalan | "Unduhan terputus" paling lama setelah 30 detik; **Coba lagi** berhasil setelah online |
| 14 | Tekan **Batalkan unduhan** | Kembali ke tawaran update |
| 15 | Di halaman izin, kembali tanpa menyalakan izinnya | "RutinKu belum boleh memasang update"; tidak ada yang diunduh |
| 16 | Tutup lembar saat mengunduh | Milikku menampilkan "Mengunduh …%", lalu dialog Android tetap muncul |
| 17 | Pasang APK bertanda tangan lain (artifact dari run sebelum Secrets diisi, atau hasil `flutter run --release` di laptop), lalu update dari situ | "Tanda tangan update ini berbeda…"; aplikasi lama tetap jalan |
| 18 | Penyimpanan HP hampir penuh, lalu update | Pesan penyimpanan; aplikasi lama tetap jalan |

Langkah 11 sampai 18 perlu versi yang lebih rendah dari rilis terbaru. Untuk mengulang, hapus aplikasi lalu pasang lagi APK `dev-latest` yang lama atau rilis sebelumnya.

Jika ada yang tidak sesuai, salin **Milikku → Log Aplikasi**. Barisnya bertanda `[rutinku.update]` dan memuat alasan asli dari Android.
