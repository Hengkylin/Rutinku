# Dokumentasi Pertemuan 8 — UX Review & Aksesibilitas (RutinKu)

**Branch:** `v1.0_dev` · **Versi:** `1.3.0-dev.3+12` · **Cara review:** aplikasi dijalankan (`flutter run`) di HP Android, lalu tiap poin dicek langsung di layar. Bukti otomatis: `test/ux_review_test.dart` (16 tes).

## Ringkasan untuk Reviewer

| No | Kriteria | Status | Yang dicek saat RUN | Posisi kode |
| --- | --- | --- | --- | --- |
| 01 | Layout adaptif (layar besar / kecil) | ✅ | Putar HP ke landscape / buka di tablet → navigasi pindah ke samping, Dashboard & Kalender jadi dua panel; huruf sistem besar tidak membuat tampilan rusak | `lib/screens/main_screen.dart`, `dashboard_screen.dart`, `calendar_screen.dart` |
| 02 | Keyboard-safe UI | ✅ | Ketik di Login, Daftar, Tambah/Edit Rutinitas, Refleksi, Profil → kolom yang sedang diisi dan tombol Simpan tetap terlihat di atas keyboard | `widgets/add_habit_bottom_sheet.dart`, `edit_habit_bottom_sheet.dart`, `reflection_bottom_sheet.dart`, layar auth & profil |
| 03 | Aksesibilitas dasar | ✅ | Semua tombol ikon punya label (tahan lama → tooltip; TalkBack membacakan), area sentuh ≥ 48×48 dp | `widgets/habit_card.dart`, `dashboard_screen.dart` |
| 04 | Feedback aksi | ✅ | Setiap aksi memberi tanda: check-in, tambah, edit, hapus, refleksi, foto, sinkron, login | `dashboard_screen.dart`, `calendar_screen.dart`, bottom sheet, `widgets/app_snackbar.dart` |

## 01 — Layout Adaptif

**Masalah sebelum review:**
- Di HP landscape (tinggi ±360 dp), header Dashboard (sapaan + kartu progres) menghabiskan hampir seluruh layar, sehingga daftar kebiasaan hampir tidak terlihat.
- Kalender bulanan lebih tinggi dari layar landscape, jadi daftar hari terpilih tidak muncul.
- Bar navigasi bawah ikut memakan tinggi layar.
- Pada huruf sistem besar, sapaan dan judul "Kebiasaan hari ini" bisa overflow.

**Perbaikan:**

| Ukuran layar | Navigasi (`MainScreen`) | Dashboard | Kalender |
| --- | --- | --- | --- |
| HP portrait (< 600 dp) | `NavigationBar` di bawah | Kolom biasa, lebar maks 720 dp | Kalender bulan + daftar |
| HP landscape (≥ 600 dp, tinggi < 560 dp) | `NavigationRail` di samping | **Dua panel**: ringkasan di kiri, daftar di kanan | **Dua panel**: kalender di kiri, agenda di kanan |
| Tablet (≥ 840 dp) | `NavigationRail` | Dua panel | Dua panel |
| Layar pendek & sempit (split screen) | `NavigationBar` | Seluruh layar ikut menggulir | Tampilan **minggu** |

Perbaikan tambahan:
- Sapaan dan judul dibungkus `Expanded`/`Flexible`, sehingga teks turun baris dan tidak overflow.
- Daftar diberi ruang bawah 88 dp supaya FAB `+` tidak menutupi tombol check-in kartu terakhir.

Bukti tes:
- `NavigationBar` di HP dan `NavigationRail` di tablet.
- Dua panel di landscape 800×360, dan tombol check-in kartu pertama tetap bisa diketuk.
- Mode gulir di 400×500.
- Tanpa overflow pada huruf 1,5× di HP 360 dp.
- Kalender dua panel.

## 02 — Keyboard-safe UI

- Semua bottom sheet (Tambah, Edit, Refleksi, edit dari halaman Pengingat) diberi padding sebesar `MediaQuery.viewInsets.bottom` dan berada di dalam `SingleChildScrollView`. Saat keyboard muncul, sheet terdorong ke atas dan kolom yang difokus digulir ke area terlihat.
- Layar Login, Daftar, Lupa Password, Kode Reset, Password Baru, dan Profil memakai `Scaffold` (menyesuaikan tinggi saat keyboard muncul) dan `SingleChildScrollView`.
- **Baru:** `keyboardDismissBehavior: onDrag` — menggeser layar menutup keyboard, jadi tombol di bawahnya bisa dijangkau.
- Tombol keyboard **Next/Done** berpindah kolom atau langsung mengirim form (`textInputAction` dan `onFieldSubmitted` di layar auth dan profil).

Bukti tes: dengan keyboard setinggi 320 dp, kolom password di Login serta kolom nama dan tombol **Simpan** di Tambah Rutinitas berada di atas keyboard.

## 03 — Aksesibilitas Dasar

| Elemen | Sebelum | Sesudah |
| --- | --- | --- |
| Tombol check-in kartu | `GestureDetector` 44 dp, tanpa label, tanpa efek sentuh | Area sentuh **48×48 dp**, efek riak, label TalkBack *"Tandai "Baca Buku" selesai"* / *"Batalkan selesai …"* (`habit_checkin_<id>`) |
| Tombol [+] / ✓ rutinitas progresif | 40 dp, [+] tanpa label | **48 dp**, label *"Tambah progres …"* + petunjuk *"Tekan lama untuk mengurangi"* |
| Ikon pensil (edit) | Tanpa label | Tooltip **"Edit rutinitas"** |
| Ikon Cloud Sync & lonceng di header | 42 dp, sync tanpa label | **48 dp**, tooltip **"Cloud Sync"** / **"Pengingat"** |
| FAB `+` | Tanpa label | Tooltip **"Tambah rutinitas"** |

Hal yang sudah baik sebelumnya:
- teks utama navy di atas latar terang (kontras tinggi);
- tombol utama setinggi 52 dp;
- `NavigationBar` dan `NavigationRail` berlabel teks;
- status tidak hanya ditandai warna, tetapi juga ikon dan teks ("Libur hari ini", "Tanpa pengingat").

Bukti tes:
- `meetsGuideline(androidTapTargetGuideline)` — semua area sentuh di Dashboard ≥ 48×48 dp;
- label pembaca layar dicek dengan `find.byTooltip` / `find.bySemanticsLabel`.

## 04 — Feedback Aksi

| Aksi pengguna | Sebelum | Sesudah |
| --- | --- | --- |
| Check-in / batal check-in | Hanya warna tombol berubah; jika gagal disimpan, status **diam-diam kembali** | SnackBar *"… selesai hari ini ✓"* / *"Check-in … dibatalkan"*; gagal → SnackBar merah *"Gagal menyimpan check-in. Coba lagi."* (juga di Kalender) |
| Simpan rutinitas baru | Sheet tertutup tanpa konfirmasi | Tombol berputar (loading), lalu *"Rutinitas "…" berhasil ditambahkan"* |
| Simpan perubahan | Sheet tertutup tanpa konfirmasi | *"Perubahan "…" disimpan"* |
| Simpan refleksi | Tidak ada loading; error tidak ditangkap | Tombol loading; gagal → SnackBar merah, sheet tetap terbuka |
| Pesan error | Ada yang tampil sebagai `Exception: …` | Teks ramah tanpa awalan teknis (`errorText`) |
| Beberapa aksi beruntun | SnackBar mengantre | Pesan lama diganti pesan terbaru (`showAppSnackBar`) |

Sudah ada sebelumnya:
- dialog konfirmasi hapus + SnackBar **Batal** (*undo*);
- loading di tombol login/daftar/profil/sinkron;
- dialog "Mantap!" saat progres [+];
- SnackBar hasil kamera dan izin (P7);
- titik status Auto-sync di ikon cloud.

Bukti tes: SnackBar saat check-in dan batal; SnackBar merah dan status kembali saat penyimpanan gagal; konfirmasi setelah rutinitas baru disimpan.

## Tambahan — Sapaan Dashboard

Sebelumnya sapaan Dashboard ditulis tetap: *"Selamat pagi, Ayo bertumbuh, Hengky!"* — tetap "pagi" di malam hari dan tetap "Hengky" untuk akun lain. Sekarang:

- **Salam mengikuti jam HP:** pagi 04.00–10.59, siang 11.00–14.59, sore 15.00–17.59, malam 18.00–03.59 (`greetingFor`).
- **Nama diambil dari profil akun yang login** (tabel `users`, cache per akun saat offline) lewat `greetingNameProvider`. Setelah nama diubah di Milikku, sapaan langsung ikut berubah. Saat logout lalu login akun lain, nama dimuat ulang.
- **Nama belum diisi atau profil gagal dimuat** → *"Ayo bertumbuh hari ini!"* (tanpa nama, tidak error).

Posisi kode: `lib/notifiers/profile_notifier.dart` (`greetingFor`, `greetingHeadline`, `greetingNameProvider`) dan header di `lib/screens/dashboard_screen.dart` (`dashboard_greeting`, `dashboard_greeting_name`). Tes: grup "Sapaan Dashboard" di `test/ux_review_test.dart` (3 tes).

## Hasil Pengujian

| Pemeriksaan | Hasil |
| --- | --- |
| `flutter analyze` | No issues found! (ran in 10.8s) |
| `flutter test` | 00:19 +352: All tests passed! (16 tes baru di `ux_review_test.dart`) |

> Catatan: tes UX baru langsung menemukan 3 overflow nyata yang sudah diperbaiki: (1) Dashboard dengan huruf 1,5× terpotong 135 px di bawah → batas "layar pendek" kini ikut ukuran huruf; (2) baris tanggal Kalender di panel landscape meluber 83 px → tanggal diberi `Expanded` + ellipsis; (3) teks progres "0 / 3 set" di kartu progresif meluber 26 px → lebar tetap 64 dp + `FittedBox`.

## Bukti Saat Aplikasi Dijalankan (HP Android, build debug, 11 Desember 2026)

| 01 Layout adaptif | 02 Keyboard-safe |
| --- | --- |
| ![HP landscape dua panel](gambar_dokumentasi-p8/p8_01_landscape.jpg) | ![Keyboard aktif](gambar_dokumentasi-p8/p8_02_keyboard.jpg) |
| HP diputar landscape: navigasi pindah ke samping (`NavigationRail`), ringkasan progres di panel kiri, daftar kebiasaan di panel kanan dan tetap bisa digulir & dicentang. | Tambah kebiasaan sambil mengetik: kolom "Nama kebiasaan" yang sedang diisi tetap terlihat di atas keyboard; sisa form bisa digulir (geser untuk menutup keyboard). |

| 03 Aksesibilitas | 04 Feedback aksi |
| --- | --- |
| ![Edit kebiasaan](gambar_dokumentasi-p8/p8_03_edit.jpg) | ![SnackBar check-in](gambar_dokumentasi-p8/p8_04_feedback.jpg) |
| Ikon pensil (area sentuh 48 dp, label TalkBack/tooltip "Edit rutinitas") membuka form Edit: label teks di atas setiap kolom, teks navy di latar putih (kontras tinggi), chip hari & tombol preset berukuran besar. | Setelah tombol check-in diketuk, muncul SnackBar hijau *"Bangun pagi" selesai hari ini ✓* dan progres naik (3 → 4 dari 5, 80%). Kartu terakhir tidak tertutup tombol `+`. |
