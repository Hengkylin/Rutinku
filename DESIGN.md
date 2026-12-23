# Desain RutinKu

Arah tampilan aplikasi beserta alasannya. Kode warna ada di `rutinku_flutter/lib/theme/app_palette.dart`, gaya komponen di `app_theme.dart`; kalau dokumen ini dan kode berbeda, kode yang berlaku.

## Arah

**Kalender balok.** Logo RutinKu adalah kalender. Di aplikasi, kalender itu menjadi papan balok 3D: satu balok untuk satu hari, tingginya adalah bagian rutinitas yang selesai. Menyelesaikan rutinitas berarti menaikkan balok, jadi bentuk 3D-nya membawa data, bukan hiasan.

* **Pembaca desain:** aplikasi pencatat rutinitas Android untuk pelajar, mahasiswa, dan pekerja di Indonesia, dibuka sebentar beberapa kali sehari.
* **Dial:** ENERGY 2 / RHYTHM 2 / MOTION 2.
* **Satu titik fokus per layar:** Tugas = "3 dari 5" dan papan balok, Kalender = lembar bulan, Analitik = grafik minggu ini, Asisten = jawaban terakhir, Milikku = pilihan tema dan profil.

## Warna

Dua warna inti (navy dan kertas/netral) ditambah satu aksen (lime). Merah dan kuning hanya untuk status.

| Peran | Terang | Gelap | Alasan |
|---|---|---|---|
| Latar | `#F6F2E9` | `#0D152B` | Terang terasa seperti kertas kalender dinding; gelap memakai navy dari logo, bukan hitam |
| Kartu | `#FFFDF8` | `#17223F` | Satu tingkat di atas latar, cukup tanpa bayangan |
| Teks | `#17264D` | `#EFF2FA` | Navy logo sebagai tinta |
| Teks pendukung | `#56607A` | `#AAB5D0` | Tetap di atas 4,5:1 pada semua permukaan |
| Tombol utama | `#1F3263` | `#DDE4F7` | Navy, supaya lime tidak dipakai untuk hal selain "selesai" |
| **Selesai** | `#C4EE4B` | `#C4EE4B` | **Lime hanya berarti "sudah selesai"**: centang, balok penuh, tanggal penuh |
| Sebagian selesai | `#6E82B4` | `#8FA3D6` | Biru redup, jelas berbeda dari lime juga untuk buta warna karena tinggi baloknya berbeda |

Status tidak pernah dibedakan oleh warna saja: selalu ada centang, tinggi, ikon, atau kata. Rasio kontras setiap pasangan dihitung oleh `test/theme_contrast_test.dart` (teks ≥ 4,5:1, kontrol dan grafik ≥ 3:1).

## Huruf

* **Roboto Condensed Bold** untuk judul dan angka besar: sempit dan tebal seperti angka pada kalender sobek, dan judul panjang berbahasa Indonesia tetap muat di 360 dp.
* **Roboto (huruf sistem)** untuk teks isi, supaya mengikuti kebiasaan baca dan ukuran huruf sistem pengguna.

Roboto Condensed dibundel di `assets/fonts/` (lisensi Apache 2.0 disertakan).

## Bentuk dan jarak

* Radius tiga tingkat: kontrol 12, kartu 18, lembar bawah 26. Tidak semua dibuat seperti kapsul, jadi bentuk membantu membedakan tombol dari wadah.
* Satu lapis wadah per kelompok. Di dalam kartu, pengelompokan memakai jarak dan garis tipis, bukan kotak di dalam kotak.
* Bayangan hanya untuk yang benar-benar melayang: tombol tambah, SnackBar, dialog.
* Target sentuh minimal 48 dp.

## Gerak

Setiap gerakan menjawab satu pertanyaan, berhenti sendiri, dan mati jika "Kurangi animasi" aktif di sistem (`reduceMotion`).

| Gerak | Untuk apa |
|---|---|
| Balok tumbuh sekali saat aplikasi dibuka (950 ms) | Memperkenalkan bahwa tinggi = data |
| Papan berputar mengikuti jari, melambat sendiri | Melihat baris yang tertutup balok di depannya |
| Balok naik/turun setelah check-in (420 ms) | Menunjukkan akibat dari ketukan barusan |
| Tombol check-in turun seperti balok ditekan | Umpan balik sentuh |
| Lembar kalender terbalik saat ganti bulan | Menunjukkan arah perpindahan |
| Balok penuh pada dialog "Target tercapai" | Menandai satu momen, hanya saat target angka tercapai |

Tidak ada animasi yang berulang tanpa henti.

## Kata-kata

* Bahasa Indonesia sehari-hari, kalimat pendek, menyebut angka dari data pengguna.
* Tombol menyebut hasilnya: "Simpan refleksi", "Liburkan setiap Selasa".
* Tanpa emoji, tanpa tanda pisah panjang, tanpa janji yang tidak bisa dibuktikan.
* Asisten menyebut buktinya ("Selasa terlewat 4 dari 4 kali") dan bilang terus terang kalau catatannya belum cukup.

## Alasan keputusan besar

* **3D digambar sendiri dengan `CustomPainter`**, bukan paket 3D: cukup untuk 28 balok, tanpa menambah ukuran APK, dan bisa dibaca pembaca layar.
* **Asisten berjalan di perangkat**, tanpa model bahasa: gratis, tetap jalan offline, dan catatan rutinitas tidak keluar dari HP. Batasnya, ia hanya menjawab soal rutinitas.
* **Tema bawaan mengikuti sistem**, bisa dikunci Terang atau Gelap di Milikku: aplikasi dibuka pagi dan malam, jadi tidak ada satu tema yang benar untuk semua.
* **Kartu dipakai untuk rutinitas** karena masing-masing punya aksi sendiri; pengaturan dan daftar pertanyaan memakai baris dalam satu panel.
* **Kalender bulan dibuat sendiri** (`MonthGrid`) menggantikan `table_calendar`: setiap tanggal menjadi tombol yang bisa dicapai keyboard dan dibacakan beserta hasilnya, dan nama harinya berbahasa Indonesia.
