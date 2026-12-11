# Dokumentasi Pertemuan 5 — Local Data & Persistence (RutinKu)

Fitur vertikal: **Manajemen Kebiasaan**, dari layar (FE) sampai penyimpanan lokal di HP.

```text
DashboardScreen / AddHabitBottomSheet / EditHabitBottomSheet   (FE)
        │  ref.read(habitNotifierProvider.notifier).addHabit(...)
        ▼
HabitNotifier                                                   (state, Riverpod)
        │  _repository.addHabit(...)
        ▼
HabitRepository                                                 (akses data)
        │  baca seluruh daftar → ubah → tulis ulang
        ▼
SharedPreferences  — kunci `rutinku_habits` (string JSON)       (penyimpanan lokal)
```

## 1. Local Data — Storage

| Item | Posisi |
| --- | --- |
| Paket | `shared_preferences` (lihat `rutinku_flutter/pubspec.yaml`) |
| Kunci penyimpanan | `HabitRepository.storageKey = 'rutinku_habits'` — `lib/repositories/habit_repository.dart` baris 11 |
| Menulis | `_saveHabitsToStorage()` (baris ±138): `json.encode(habits.map((h) => h.toMap()))` → `prefs.setString(...)` |
| Membaca | `fetchHabits()` (baris ±148): `prefs.getString(...)` → `json.decode` → `HabitModel.fromMap` |

Seluruh daftar rutinitas disimpan sebagai **satu string JSON**. Setiap operasi tulis berjalan di antrian `_locked()` agar ketukan cepat tidak saling menimpa.

## 2. Data Model

File: `lib/models/habit_model.dart`

| Entity | Field | Serialisasi |
| --- | --- | --- |
| `HabitModel` (baris 86) | `id`, `title`, `category`, `reminderTime`, `parentHabitId`, `targetValue`, `unit`, `scheduledDays`, `records` | `toMap()` (baris ±348), `fromMap()` (baris ±362) |
| `HabitRecord` (baris 4) | `date`, `status`, `currentValue`, `mood`, `note`, `momentImagePath` | `toMap()` (baris 45), `fromMap()` (baris 54) |

`fromMap()` memberi nilai bawaan untuk field baru (`targetValue` = 1, `currentValue` = 0, `scheduledDays` kosong = setiap hari, `completedDates` lama → `records`), sehingga data dari versi aplikasi lama tetap terbaca.

## 3. CRUD

| Operasi | Layar (FE) | Notifier (`habit_notifier.dart`) | Repository (`habit_repository.dart`) |
| --- | --- | --- | --- |
| **Create** | Tombol **+** → templat → `AddHabitBottomSheet` → **Simpan** | `addHabit()` | `addHabit()` |
| **Read** | `DashboardScreen` & `CalendarScreen` membaca `habitNotifierProvider` | `build()`, `retryFetch()` | `fetchHabits()` |
| **Update** | Tekan lama kartu → `EditHabitBottomSheet` → **Simpan perubahan**; check-in, progres [+], refleksi mood, foto | `updateHabit()`, `toggleCheckIn()`, `incrementHabitProgress()`, `updateHabitRecord()` | `updateHabit()`, `toggleCheckIn()`, `incrementHabitProgress()`, `updateRecordDetails()`, `saveMomentImage()` |
| **Delete** | Geser kartu ke kiri, atau tombol hapus di form edit; **Batal** di SnackBar | `deleteHabit()`, `restoreHabit()` (undo) | `deleteHabit()`, `restoreHabit()` |

## 4. Persistence Test

`test/persistence_test.dart` — "restart aplikasi" disimulasikan dengan membuat `HabitRepository` baru (tidak ada data di memori, semua dibaca ulang dari `SharedPreferences`):

1. CRUD lengkap: buat → *restart* → baca → ubah → *restart* → hapus → *restart* → kosong.
2. Riwayat check-in, progres, mood, dan catatan ikut tersimpan.
3. Data tersimpan sebagai string JSON di kunci `rutinku_habits`.
4. Data versi lama (tanpa field baru) tetap terbaca.

Tes terkait lain: `checkin_test.dart` (*persists data across restarts*), `habit_write_queue_test.dart` (tulis beruntun tidak saling menimpa).

| Hasil | |
| --- | --- |
| `flutter analyze` | `No issues found!` |
| `flutter test` | `00:18 +319: All tests passed!` (termasuk 4 tes `persistence_test.dart`) |

## 5. Demo (video singkat)

1. Buka aplikasi → **Create** rutinitas "Minum Air" target 8 gelas.
2. Tekan [+] dua kali (progres 2 / 8) → **Update**: tekan lama kartu, ubah nama menjadi "Minum 2L Air".
3. **Tutup aplikasi sepenuhnya** (geser dari daftar aplikasi terbaru), lalu buka lagi → rutinitas & progres masih ada (**Read**). Lakukan dalam **mode pesawat** agar terlihat data berasal dari penyimpanan lokal, bukan cloud.
4. **Delete**: geser kartu ke kiri → tutup & buka lagi → rutinitas tetap terhapus.

[link video / screenshot]
