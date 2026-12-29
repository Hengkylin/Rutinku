# RutinKu v1.5.2: pengingat tetap tepat setelah update

**Tanggal:** 29 Desember 2026 · **Versi:** `1.5.2+20` · **Sebelumnya:** v1.5.1
**Pasang:** dari dalam aplikasi v1.4.0 atau lebih baru (**Milikku → Update Aplikasi**), atau `RutinKu-v1.5.2.apk` di halaman Releases.

## Catatan untuk pengguna

### Diperbaiki
- Setelah aplikasi diperbarui, pengingat lama tidak lagi berisiko tertinggal dan berbunyi untuk rutinitas yang sudah diubah atau dihapus.
- Saat HP berpindah zona waktu, misalnya dari WIB ke WITA, pengingat menyesuaikan begitu aplikasi dibuka. Pengingat 07.00 tetap berbunyi pukul 07.00.

### Setelah memasang
- Buka aplikasi sekali supaya semua pengingat disusun ulang. Rutinitas dan riwayatmu tidak berubah.

## Untuk pengembang
- `flutter analyze` tanpa isu, `flutter test` 670 lulus.
- ID alarm berganti rumus (FNV-1a, bukan `String.hashCode`). Alarm ber-ID lama dibatalkan oleh `HabitRepository.refreshReminders` saat aplikasi pertama dibuka.
- Kunci baru di perangkat: `rutinku_reminder_stamp` (versi aplikasi dan zona waktu). Data rutinitas dan cadangan cloud tidak berubah.
- Perpindahan dari v1.5.1 diuji dengan kode kedua versi dan daftar alarm tiruan. Belum dicoba di HP Android sebelum rilis.
