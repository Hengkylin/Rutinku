# Dokumentasi Pertemuan 4 — State Management, Form & Validasi (RutinKu)

Dua fitur memakai **Riverpod** secara konsisten dengan pembagian tanggung jawab yang sama:

```text
Widget (screens/ & widgets/)  →  Notifier (notifiers/)  →  Repository (repositories/)  →  Penyimpanan
   tampilan + input form          state & logika            akses data                   SharedPreferences / Supabase
```

## Fitur 1 — Manajemen Kebiasaan

| Lapisan | File | Tanggung jawab |
| --- | --- | --- |
| Widget | `lib/screens/dashboard_screen.dart` | `ref.watch(habitNotifierProvider).when(loading / error / data)` |
| Widget (form) | `lib/widgets/add_habit_bottom_sheet.dart` | Form tambah, validasi `Validators.validateHabitTitle`, `_isSubmitting` |
| Notifier | `lib/notifiers/habit_notifier.dart` | `HabitNotifier` (`AsyncNotifier<List<HabitModel>>`): `build()`, `retryFetch()`, `addHabit()` |
| Repository | `lib/repositories/habit_repository.dart` | Baca/tulis daftar rutinitas di `SharedPreferences` |

**Proses:** Dashboard dibuka → `HabitNotifier.build()` memanggil `HabitRepository.fetchHabits()` → state `AsyncLoading`, lalu `AsyncData(list)` atau `AsyncError`. Pengguna menekan **+** → mengisi form → validasi → `HabitNotifier.addHabit()` → repository menyimpan → notifier memuat ulang daftar → Dashboard menampilkan rutinitas baru.

## Fitur 2 — Profil

| Lapisan | File | Tanggung jawab |
| --- | --- | --- |
| Widget | `lib/screens/profile_screen.dart` | `ref.watch(profileNotifierProvider).when(loading / error / data)`; empty state jika nama belum diisi |
| Widget (form) | `lib/widgets/profile_form.dart` | Input nama & telepon, validasi `Validators`, `_isSaving` |
| Notifier | `lib/notifiers/profile_notifier.dart` | `ProfileNotifier` (`AsyncNotifier<ProfileData>`): `build()`, `retry()`, `save()` |
| Repository | `lib/repositories/profile_repository.dart` | `fetchProfile()` & `updateProfile()` ke tabel Supabase `users` |

**Proses:** Tab **Milikku** dibuka → `ProfileNotifier.build()` memanggil `fetchProfile()` (select tabel `users` milik akun yang login, dilindungi RLS) → loading, lalu data/empty/error. Pengguna mengisi nama & telepon → validasi → `ProfileNotifier.save()` → `updateProfile()` → state diperbarui, empty state hilang, SnackBar sukses.

## Enam Kondisi UI

| Kondisi | Fitur 1 — Kebiasaan | Fitur 2 — Profil |
| --- | --- | --- |
| 1. Initial loading | `CircularProgressIndicator` di Dashboard (`AsyncLoading`) | `profile_loading` |
| 2. Data berhasil dimuat | Kartu rutinitas (`AsyncData`) | Form terisi nama & telepon |
| 3. Empty state | "Belum ada rutinitas. Yuk, buat kebiasaan pertamamu!" | `profile_empty_state` "Profil belum diisi…" |
| 4. Error + retry | Pesan error + tombol **Coba Lagi** → `retryFetch()` | `profile_error_state` + **Coba Lagi** → `retry()` |
| 5. Validasi form | "Nama kebiasaan tidak boleh kosong" / "Minimal 3 karakter" | "Nama wajib diisi", "Nama minimal 3 karakter", "Nomor telepon harus berupa angka" |
| 6. Loading submit (anti double tap) | Tombol **Simpan** berisi spinner & `onPressed: null` | `PrimaryButton` `profile_save_button` berisi spinner & nonaktif |

## Widget Test

`test/state_management_test.dart` — satu tes per kondisi untuk tiap fitur (12 tes), memakai repository palsu (`FakeHabitRepository`, `FakeProfileRepository`) lewat override provider, sehingga tidak menyentuh Supabase atau penyimpanan HP. Ditambah `test/profile_form_test.dart` (4 tes form profil).

| Hasil | |
| --- | --- |
| `flutter analyze` | `No issues found!` |
| `flutter test` | `00:17 +315: All tests passed!` (termasuk 12 tes `state_management_test.dart` dan 6 tes `profile_form_test.dart`) |

## Dokumentasi Visual

| Kondisi | Kebiasaan | Profil |
| --- | --- | --- |
| Loading | [screenshot] | [screenshot] |
| Data | [screenshot] | [screenshot] |
| Empty | [screenshot] | [screenshot] |
| Error + retry (mode pesawat) | [screenshot] | [screenshot] |
| Validasi | [screenshot] | [screenshot] |
| Loading submit | [screenshot] | [screenshot] |

## Temuan saat uji di HP

Saat **Simpan** ditekan dalam keadaan offline, SnackBar menampilkan teks error mentah (`ClientException with SocketException: Failed host lookup … rest/v1/users?id=eq.<user id>`), termasuk alamat server dan ID akun. Perbaikan: `ProfileRepository.saveErrorMessage()` mengenali error jaringan dan menampilkan *"Gagal menyimpan profil. Tidak dapat terhubung ke server. Periksa koneksi internet, lalu coba lagi."*; detail asli tetap tercatat di log. Ditambah 2 tes di `profile_form_test.dart`.

**Bukti di HP (11 Des 10:03, mode pesawat):** SnackBar kini menampilkan *"Gagal menyimpan profil. Tidak dapat terhubung ke server. Periksa koneksi internet, lalu coba lagi."* tanpa alamat server atau ID akun. [screenshot sebelum & sesudah]

## AI Usage Record

* **Tool:** Claude (sebelumnya Gemini & Antigravity untuk fitur Kebiasaan, lihat `docs/docs.md`).
* **Prompt utama:** "Terapkanlah 2 fitur untuk mengimplementasikan state management … minimal enam kondisi UI: initial loading, data berhasil dimuat, empty state, error state dengan tombol retry, validasi input pada form, serta loading saat proses submit … pisahkan tanggung jawab antara widget, notifier, serta repository. Sertakan widget test untuk setiap state utama." (Fitur Profil dipilih dan diubah dari non-Riverpod menjadi Riverpod agar konsisten.)
* **Bagian yang saya periksa / perbaiki sendiri:** [isi, mis. menguji error state dengan mode pesawat di HP, memeriksa RLS tabel `users`, memastikan profil berganti saat login akun lain]
