# Dokumentasi — Project Review: Finding Bug, Fixing Bug & Small Feature (RutinKu)

Branch: `v1.0_dev` · Versi: `1.3.0-dev.3+12`

## 1. Ringkasan Review

Review dilakukan pada kode `rutinku_flutter/lib` (layar, notifier, repository, model) dengan menelusuri alur yang sering dipakai: tambah/edit rutinitas, habit stacking, rutinitas bertarget (progressive habit), restore cloud, sinkron otomatis, dan ganti akun.

| No | Temuan | Jenis | Tingkat | Status |
| --- | --- | --- | --- | --- |
| 1 | Pengingat tidak aktif setelah restore / ganti akun | Bug | Tinggi | Diperbaiki |
| 2 | Edit rutinitas yang induknya (habit stacking) sudah dihapus memicu error Dropdown; rantai induk bisa melingkar | Bug | Sedang | Diperbaiki |
| 3 | Progres rutinitas bertarget tidak bisa dikoreksi jika [+] tertekan tidak sengaja | Fitur kecil | — | Ditambahkan |
| 4 | APK dev-latest tidak bisa dipasang di atas versi lama (signature berbeda, temuan P12) | Catatan | Sedang | Tindak lanjut berikutnya |
| 5 | Menghapus rutinitas tidak menghapus file foto momennya | Catatan | Rendah | Tindak lanjut berikutnya |

## 2. Finding Bug

### Bug 1 — Pengingat tidak aktif setelah restore / ganti akun

**Langkah reproduksi**
1. Buat rutinitas dengan jam pengingat, tunggu sinkron (titik cloud hijau).
2. Hapus data aplikasi (Clear storage) atau pakai HP lain, lalu login.
3. Rutinitas kembali dari cloud (restore otomatis), tetapi **notifikasi tidak pernah muncul** pada jam pengingatnya.

Hal yang sama terjadi pada Restore manual di layar Cloud Sync dan saat login dengan akun lain. Sebaliknya, setelah Restore manual, alarm rutinitas lama yang tidak ada di data cloud **tetap muncul**.

**Penyebab:** pengingat hanya dijadwalkan saat rutinitas disimpan lewat `HabitRepository` (tambah/edit/check-in). Restore menulis data langsung ke SharedPreferences, dan pergantian akun hanya membatalkan alarm (`cancelAllReminders`) tanpa menjadwalkan ulang.

**Dampak:** pengguna di HP baru kehilangan fitur inti (pengingat) tanpa tanda apa pun, atau mendapat pengingat untuk rutinitas yang sudah tidak ada.

### Bug 2 — Habit stacking dengan induk yang sudah dihapus

**Langkah reproduksi**
1. Buat rutinitas A, lalu rutinitas B yang ditautkan ke A (habit stacking).
2. Hapus A (geser ke kiri).
3. Buka edit B.

**Penyebab:** `DropdownButtonFormField` di `EditHabitBottomSheet` diberi nilai awal `parentHabitId` milik A, padahal A sudah tidak ada di daftar pilihan. Flutter mensyaratkan nilai Dropdown ada tepat satu di daftar item.

**Dampak:** di build debug muncul layar error merah (*There should be exactly one item with DropdownButton's value*); di APK release pilihan tampil kosong sementara data B masih menunjuk ke A yang sudah dihapus. Selain itu, daftar pilihan induk memuat turunan rutinitas itu sendiri, sehingga A → B → A (rantai melingkar) bisa dibuat.

## 3. Fixing Bug

### Perbaikan Bug 1
- `HabitRepository.rescheduleAllReminders()`: batalkan semua alarm lalu jadwalkan ulang setiap rutinitas yang punya jam pengingat (harian atau per hari), berjalan di antrian tulis yang sama (`_locked`).
- `reminderResyncProvider` dipanggil setelah data diganti dari luar:
  - `SyncNotifier.restoreData()` (Restore manual);
  - `AutoSyncNotifier` setelah restore otomatis dan setelah berganti akun.
- Kegagalan menjadwalkan (mis. izin notifikasi ditolak) dicatat ke log dan **tidak** menggagalkan restore.

### Perbaikan Bug 2
- `EditHabitBottomSheet.parentOptionsFor()`: pilihan induk tidak memuat rutinitas itu sendiri dan seluruh turunannya (mencegah rantai melingkar).
- `EditHabitBottomSheet.validParentId()`: induk yang sudah dihapus dianggap "Tidak ditautkan (Mandiri)", baik saat form dibuka maupun saat disimpan, sehingga Dropdown selalu menerima nilai yang ada di daftarnya.

## 4. Small Feature — Koreksi Progres Rutinitas Bertarget

Sebelumnya, rutinitas bertarget (mis. 8 gelas) hanya bisa ditambah. Salah tekan [+] tidak bisa dibatalkan, dan setelah target tercapai tombol centang hijau tidak bisa diketuk.

- **Ketuk centang hijau** atau **tekan lama tombol [+]** → progres hari ini berkurang 1, muncul SnackBar *"Progres dikurangi: 2 / 8 gelas"*.
- Progres tidak pernah di bawah 0. Jika turun di bawah target, status kembali "belum selesai", sehingga streak, persentase hari ini, dan pengingat ikut menyesuaikan.
- Mood, catatan, dan foto momen hari itu tidak hilang.
- Logika ada di `HabitModel.decrementProgress()`, dipakai bersama oleh `HabitNotifier` (optimistic UI) dan `HabitRepository` (penyimpanan), sesuai pola `incrementProgress`.

## 5. Pengujian

`test/project_review_test.dart` (12 tes) dan tambahan 3 tes di `test/auto_sync_test.dart`, total **298 tes** (301 setelah tes `PrimaryButton` ditambahkan).

| Kelompok | Tes |
| --- | --- |
| Fitur koreksi progres | 2 → 1; dari target tercapai kembali belum selesai; progres 0 tidak berubah; mood/catatan/foto utuh; repository menyimpan; widget: ketuk centang hijau → [+] kembali + SnackBar |
| Bug 1 | `rescheduleAllReminders` membatalkan alarm lama & hanya menjadwalkan rutinitas berpengingat; Restore manual menyusun ulang pengingat; restore tetap berhasil walau penjadwalan gagal; restore otomatis, ganti akun, dan data sama (tidak menyusun ulang) |
| Bug 2 | pilihan induk tanpa diri sendiri & turunan; induk terhapus → tidak ditautkan; form edit terbuka tanpa error |

## 6. Bukti Hasil

| Pemeriksaan | Hasil |
| --- | --- |
| `flutter analyze` | `No issues found!` |
| `flutter test` | `00:15 +301: All tests passed!` (298 tes project review + 3 tes `PrimaryButton` dari review Pertemuan 3) |
| GitHub Actions (push `v1.0_dev`) | [isi: run #, screenshot] |
| HP: logout → login lagi → pengingat dijadwalkan ulang | Log Aplikasi 11 Des 09:33:37: *"Data lokal akun ini dikembalikan dari simpanan"* lalu *"Pengingat #986592312 dijadwalkan harian pukul 11:13"* (sebelum perbaikan, baris pengingat tidak muncul setelah login) |
| HP: A ← B ditautkan, hapus A, edit B → form terbuka normal | [isi + screenshot] |
| HP: rutinitas 8 gelas, salah tekan [+], ketuk centang/tekan lama → progres berkurang | [isi + screenshot] |

**Ketahanan saat server/jaringan bermasalah (log 8 Des):** server Supabase sempat membalas *error code 526* lalu HP offline (*Failed host lookup*). Error tidak ditampilkan ke pengguna, sinkron otomatis menandai *"akan dicoba lagi"*, dan pukul 12:44:05 tercatat *"Backup otomatis berhasil"*.
