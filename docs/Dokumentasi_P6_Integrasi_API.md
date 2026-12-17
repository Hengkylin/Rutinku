# Dokumentasi Pertemuan 6 — Integrasi API & Vertical Slice (RutinKu)

> Catatan: `docs/laporan_praktikum.md` dan `docs/docs_p6.md` menjelaskan versi awal P6 yang masih memakai *Mock API* JSONPlaceholder dengan paket `http`. Sejak itu backend diganti ke **Supabase** (Auth + PostgreSQL). Dokumen ini menjelaskan kondisi sekarang.

## Jawaban untuk Reviewer

| Pertanyaan | Jawaban |
| --- | --- |
| **Apakah sudah ada koneksi ke API?** | **Ya.** Fitur **Cloud Sync** menyimpan (*backup*) dan memuat (*fetch/restore*) data rutinitas ke/dari **Supabase REST API** (PostgREST, tabel `user_data`), dengan login Supabase Auth. Data tiap akun dilindungi *Row Level Security* (`auth.uid() = user_id`). |
| **Apakah sudah ada unit test?** | **Ya.** 6 tes wajib di `test/api_sync_test.dart`, ditambah 10 tes lapisan repository di `test/sync_repository_test.dart` dan 4 widget test state layar di `test/sync_screen_test.dart`. |

## Vertical Slice: Cloud Sync

```text
SyncScreen (UI)            lib/screens/sync_screen.dart
   │ ref.watch(syncNotifierProvider) → loading / empty / error+retry / success
   ▼
SyncNotifier (state)       lib/notifiers/sync_notifier.dart
   │ fetchData(), retry(), backupData(), restoreData()
   ▼
SyncRepository (data)      lib/repositories/sync_repository.dart
   │ fetchHabitsFromCloud(), backupHabitsToCloud(), restoreHabitsFromCloud()
   ▼
Supabase REST API          tabel user_data: { user_id, sync_data: { habits: "<JSON>" } }
   │ parseHabits() → HabitModel.fromMap()
   ▼
HabitModel (model)         lib/models/habit_model.dart
```

| Arah | Request ke API | Kode |
| --- | --- | --- |
| **Menyimpan ke backend** (Backup) | `from('user_data').upsert({user_id, sync_data}, onConflict: 'user_id')` | `SyncRepository.backupHabitsToCloud()` |
| **Memuat dari backend** (Fetch) | `from('user_data').select().eq('user_id', id).maybeSingle()` | `SyncRepository.fetchHabitsFromCloud()` → `habitsStringFromRow()` → `parseHabits()` |
| **Memulihkan** (Restore) | sama seperti Fetch, lalu menimpa data di HP | `SyncRepository.restoreHabitsFromCloud()` |

Selain itu fitur **Profil** juga terhubung ke API (tabel `users`: `select` & `update`), dan **sinkron otomatis** memakai repository yang sama di latar belakang.

## Kondisi UI (SyncScreen)

| Kondisi | Tampilan |
| --- | --- |
| Loading | `CircularProgressIndicator` + "Menyinkronkan data..." |
| Empty | "Data di cloud masih kosong" + tombol **Tarik Ulang Data**; tombol Backup tetap aktif |
| Error | Ikon peringatan + pesan error + tombol **Coba Lagi** |
| Success | Daftar rutinitas dari cloud + tombol **Backup Data Lokal ke Cloud** (`sync_backup_button`) |
| Retry | **Coba Lagi** memanggil `SyncNotifier.retry()` → kembali ke Loading |

## Unit Test

### 6 tes wajib — `test/api_sync_test.dart` (notifier + repository *mock* `mocktail`)

| No | Syarat | Tes |
| --- | --- | --- |
| 1 | Model valid | `HabitModel.fromMap` dengan map JSON yang benar |
| 2 | Model invalid | `HabitModel.fromMap` dengan tipe data salah → `TypeError` |
| 3 | API sukses | `fetchData()` → state berisi `List<HabitModel>` dari cloud |
| 4 | Data kosong | cloud kosong → `AsyncData` list kosong |
| 5 | HTTP/request gagal | repository melempar `Exception` → `AsyncError`, `retry()` memanggil ulang |
| 6 | JSON rusak | repository melempar `FormatException` → `AsyncError` |

### Lapisan repository — `test/sync_repository_test.dart` (tanpa server)

Fungsi pemetaan respons API dipisah menjadi `SyncRepository.habitsStringFromRow()` dan `SyncRepository.parseHabits()` (dipakai persis oleh fetch & restore), sehingga bisa diuji langsung:

* JSON valid → `HabitModel`; data kosong (`[]` / string kosong) → list kosong;
* JSON rusak / bukan list → `FormatException`; item tidak sesuai model → `TypeError`;
* baris belum ada / field kosong → `null`; `habits` berupa string JSON maupun array JSONB terbaca; `sync_data` rusak → `FormatException`;
* tanpa sesi login, fetch & backup ditolak dengan pesan "belum login" sebelum memanggil server (`SupabaseClient` di-*mock*).

| Hasil | |
| --- | --- |
| `flutter analyze` | `No issues found!` |
| `flutter test` | `00:19 +329: All tests passed!` (termasuk 7 tes `api_sync_test.dart` dan 10 tes `sync_repository_test.dart`) |

## Temuan saat review

Di Supabase Table Editor, kolom `updated_at` tabel `user_data` untuk akun utama masih bertanggal 27 Oktober 2026 walau log aplikasi mencatat backup berhasil berkali-kali pada 11 Desember: kolom itu hanya terisi saat baris dibuat, tidak diperbarui oleh `upsert`. Perbaikan: migration `user_data_set_updated_at` menambah trigger yang mengisi `updated_at = now()` setiap baris diubah, sehingga waktu backup terakhir terlihat di tabel. Kode aplikasi tidak berubah.

## Demo

1. Login → tab Tugas → ikon cloud → layar **Cloud Sync** (Loading → Success, daftar dari Supabase).
2. Tambah rutinitas → **Backup Data Lokal ke Cloud** → cek Supabase Table Editor, tabel `user_data` berubah dan `updated_at` menunjukkan waktu backup barusan.
3. Mode pesawat → **Tarik Ulang Data** → Error + **Coba Lagi** → matikan mode pesawat → **Coba Lagi** → Success.
4. Akun baru tanpa backup → Empty "Data di cloud masih kosong".

[screenshot / link video]
