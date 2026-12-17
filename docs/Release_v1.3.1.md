# RutinKu v1.3.1 — Rilis Final (perbaikan)

**Tanggal:** Desember 2026 · **Versi:** `1.3.1+14` · **Sebelumnya:** v1.3.0
**Unduh:** `RutinKu-v1.3.1.apk` di halaman Releases (Android 8.0+). Bisa langsung dipasang di atas v1.3.0 (data tetap ada).

## Perbaikan bug
- **Ikon status bar hilang di Dashboard:** setelah membuka Kalender, Analitik atau Milikku lalu kembali ke Tugas, jam, baterai, sinyal dan ikon notifikasi berwarna putih di atas latar terang sehingga tidak terlihat. Penyebabnya, AppBar navy di halaman lain mengubah ikon status bar menjadi putih, sedangkan Dashboard (tanpa AppBar) tidak mengembalikannya. Dashboard kini memasang gaya status bar sendiri (`AnnotatedRegion` dengan ikon gelap).

## Pengujian
- `flutter analyze`: tanpa isu.
- `flutter test`: 373 unit & widget test lulus (2 tes baru di `test/status_bar_test.dart`).
- Uji di HP Android: pindah Tugas → Kalender/Analitik/Milikku → Tugas, ikon status bar tetap terlihat.

## Catatan
- Semua fitur v1.3.0 tetap sama; lihat `docs/Release_v1.3.0.md`.
- APK ditandatangani *debug key* (cukup untuk penguji, belum untuk Google Play).
