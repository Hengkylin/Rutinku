# Desain RutinKu

Arah tampilan aplikasi beserta alasannya. Kode warna ada di `rutinku_flutter/lib/theme/app_palette.dart`, gaya komponen di `app_theme.dart`; kalau dokumen ini dan kode berbeda, kode yang berlaku.

## Arah

**Kalender dari logo.** Logo RutinKu adalah kalender berkepala ungu dengan dua cincin dan petak bercentang toska. Bentuk itu dipakai sekali di Beranda (`CalendarSheet`), dan isinya papan balok 3D: satu balok untuk satu hari, tingginya adalah bagian rutinitas yang selesai. Menyelesaikan rutinitas berarti menaikkan balok, jadi bentuk 3D-nya membawa data, bukan hiasan.

* **Pembaca desain:** aplikasi pencatat rutinitas Android untuk pelajar, mahasiswa, dan pekerja di Indonesia, dibuka sebentar beberapa kali sehari.
* **Dial:** ENERGY 2 / RHYTHM 2 / MOTION 2.
* **Satu titik fokus per layar:** Tugas = "3 dari 5" dan papan balok, Kalender = lembar bulan, Analitik = grafik minggu ini, Asisten = jawaban terakhir, Milikku = pilihan tema dan profil.

## Warna

Semua warna diambil dari logo: ungu dan navy sebagai warna inti di atas putih keunguan, ditambah satu aksen (toska). Merah dan kuning hanya untuk status. Gradasi di logo sengaja tidak dibawa ke aplikasi.

| Peran | Terang | Gelap | Alasan |
|---|---|---|---|
| Latar | `#F5F4FC` | `#11132E` | Putih keunguan latar logo, jadi logo di Login menyatu; gelap memakai navy, bukan hitam |
| Kartu | `#FFFFFF` | `#1B1F47` | Satu tingkat di atas latar, cukup tanpa bayangan |
| Teks | `#21327B` | `#F1F1FD` | Navy tulisan "RutinKu" di logo |
| Teks pendukung | `#565C8A` | `#B4B8DE` | Tetap di atas 4,5:1 pada semua permukaan |
| Kepala kalender | `#594BD4` | `#594BD4` | Ungu kepala kalender di logo, sama di kedua tema |
| Tombol utama | `#594BD4` | `#B0A6FF` | Ungu, supaya toska tidak dipakai untuk hal selain "selesai" |
| **Selesai** | `#3CC7AA` | `#3CC7AA` | **Toska hanya berarti "sudah selesai"**: centang, balok penuh, tanggal penuh. Centangnya navy, karena putih di atas toska hanya 2,1:1 |
| Belum selesai | `#E4E6FA` | `#272C60` | Petak kosong seperti di logo, tanpa centang |
| Sebagian selesai | `#6E79DB` | `#8C96F2` | Ungu muda, jelas berbeda dari toska juga untuk buta warna karena tinggi baloknya berbeda |

Status tidak pernah dibedakan oleh warna saja: selalu ada centang, tinggi, ikon, atau kata. Rasio kontras setiap pasangan dihitung oleh `test/theme_contrast_test.dart` (teks ≥ 4,5:1, kontrol dan grafik ≥ 3:1).

## Huruf

* **Roboto Condensed Bold** untuk judul dan angka besar: sempit dan tebal seperti angka pada kalender sobek, dan judul panjang berbahasa Indonesia tetap muat di 360 dp.
* **Roboto (huruf sistem)** untuk teks isi, supaya mengikuti kebiasaan baca dan ukuran huruf sistem pengguna.

Roboto Condensed dibundel di `assets/fonts/` (lisensi Apache 2.0 disertakan).

## Bentuk dan jarak

* Radius tiga tingkat: kontrol 12, kartu 18, lembar bawah 26. Tidak semua dibuat seperti kapsul, jadi bentuk membantu membedakan tombol dari wadah.
* Satu lapis wadah per kelompok. Di dalam kartu, pengelompokan memakai jarak dan garis tipis, bukan kotak di dalam kotak.
* Bayangan hanya untuk yang benar-benar melayang: SnackBar dan dialog. Tombol tambah duduk di samping judul daftar, supaya tidak menutupi tombol check-in.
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

Panduan awal bergerak lebih banyak daripada layar harian, karena hanya dilihat sekali. Judulnya selalu langsung terbaca; isinya bergerak saat halamannya tiba dan tidak diulang saat pengguna kembali.

| Gerak di panduan | Untuk apa |
|---|---|
| Lembar kalender jatuh dari cincinnya, papan berputar ke tempatnya | Memperkenalkan bentuk dari logo, dan bahwa papannya benda yang bisa diputar |
| Gelombang balok dari hari ini saat harinya penuh | Menandai hasil percobaan pertama; baloknya melompat, tingginya tidak berubah karena tinggi adalah data |
| Garis melebar dua kali dari tombol atau kartu | Menunjukkan apa yang bisa dicoba, hilang begitu dicoba |
| Batang hari terlewat tumbuh, lalu yang tertinggi berganti warna | Memperlihatkan bagaimana pola terbaca sebelum menyebut kesimpulannya |
| Penanda langkah terisi mengikuti geseran halaman | Menunjukkan posisi dan arah |
| Lonceng berayun sekali | Tanda izin notifikasi baru saja menyala |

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
* **Kartu rutinitas hanya memuat yang dibutuhkan untuk menyelesaikannya.** Foto, refleksi, edit, dan balok 7 hari ada di menu yang terbuka saat kartu diketuk.
* **Panduan awal paling banyak empat halaman, masing-masing dengan susunan berbeda**, dan selalu bisa dilewati. Halaman 1 dan 2 mengajar dengan dicoba (balok yang naik, kartu yang membuka menu) memakai komponen asli, bukan ilustrasi. Halaman 3 menumbuhkan grafik Analitik dari data contoh, lalu menyebut tempat menemukannya dengan ikon yang sama seperti ikon tab. Halaman 4 berisi pilihan yang langsung berlaku.
* **Ikon memakai Material bergaris** karena sama dengan ikon sistem Android yang sudah dikenal pengguna. Setiap ikon mewakili isinya (tetes air untuk minum), tidak ada ikon hiasan.
* **Ungu di atas gelap** hanya karena itu warna kepala kalender di logo. Tidak ada gradasi, cahaya, atau kaca di tema mana pun.
