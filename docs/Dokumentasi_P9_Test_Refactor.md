# Dokumentasi Pertemuan 9 — Test & Refactor (Hindari Duplikasi Kode)

**Branch:** `v1.0_dev` · **Versi:** `1.3.0-dev.3+12`

## Ringkasan untuk Reviewer

| Kriteria | Status | Bukti |
| --- | --- | --- |
| Tidak ada duplikasi kode | ✅ | 4 duplikasi dipusatkan (langkah A–D), dijaga `test/refactor_guard_test.dart` |
| Pemisahan tanggung jawab (fungsi kecil, fokus) | ✅ | `ProfileForm` → input & status UI, `Validators` → aturan input, `ProfileRepository` → request API; dicek otomatis oleh tes penjaga |
| Siklus **tes awal lulus → pindahkan satu bagian → tes ulang → commit** | ✅ | 4 putaran, masing-masing satu commit (tabel di bawah) |

## 1. Pemisahan Tanggung Jawab — Fitur Profil

| Bagian | File | Tanggung jawab | Tidak boleh |
| --- | --- | --- | --- |
| **ProfileForm** | `lib/widgets/profile_form.dart` | Field nama & telepon, tombol Simpan + loading (`_isSaving`), SnackBar error. Fungsi kecil: `_handleSubmit`, `_setSaving`, `_buildTextField`, `_syncInitialValue` | Menulis aturan input sendiri, memanggil Supabase / SharedPreferences |
| **Validators** | `lib/utils/validators.dart` | Aturan input murni: `validateName`, `validatePhone`, `normalize`, `normalizeOptional`, … | Bergantung pada UI (Flutter Material) atau API |
| **ProfileNotifier** | `lib/notifiers/profile_notifier.dart` | State layar (loading / data / error) dan `save()` | — |
| **ProfileRepository** | `lib/repositories/profile_repository.dart` | Request API ke tabel `users` (`fetchProfile`, `updateProfile`), cache lokal per akun, pesan error | Bergantung pada UI atau `Validators` |

Alur simpan: `ProfileForm._handleSubmit` → validasi (`Validators.validateName/validatePhone`) → normalisasi (`Validators.normalize`) → `ProfileNotifier.save` → `ProfileRepository.updateProfile` (Supabase) → loading selesai atau SnackBar error.

## 2. Siklus Refactor per Langkah

Tes awal: **352 tes lulus** (akhir P8).

| Langkah | Duplikasi sebelumnya | Dipindahkan ke | Tes ulang | Commit |
| --- | --- | --- | --- | --- |
| **A** Pesan error | `toString().replaceFirst('Exception: ', '')` di `ProfileForm`, `ProfileScreen`, `HabitCard` (2×), `ProfileRepository`; error state Dashboard/Kalender/Cloud Sync menampilkan teks mentah. `ProfileScreen` juga memanggil `Supabase.instance.client.auth` langsung | `errorText()` di `lib/utils/error_text.dart` (tanpa Flutter, dipakai UI & repository); email profil lewat `AuthService` | 358 ✅ | `d640fa4` `refactor(p9): pesan error satu sumber (errorText) & profil lewat AuthService` |
| **B** Form rutinitas | `_inputDecoration` (±25 baris), 5 label, kepala sheet identik di form Tambah & Edit; tombol simpan + spinner disalin di Tambah, Edit, Refleksi | `habitInputDecoration()`, `HabitFieldLabel`, `HabitSheetHeader` (`lib/widgets/habit_form_parts.dart`); tombol → `PrimaryButton` yang sudah ada | 360 ✅ | `4a3ff3e` `refactor(p9): bagian form rutinitas dipakai bersama (habit_form_parts, PrimaryButton)` |
| **C** Membuka form | `showModalBottomSheet` + padding keyboard disalin di Dashboard (menu tekan lama & tombol +), `HabitCard`, halaman Pengingat | `showHabitFormSheet()` (`lib/widgets/habit_sheet.dart`) + `AddHabitBottomSheet.show` / `EditHabitBottomSheet.show` | 361 ✅ | `469ba09` (digabung dengan D, lihat catatan) |
| **D** Warna | `Color(0xFF1E293B)` ditulis 46×, `_navy`/`_lime` dideklarasi ulang di 12 file, `PrimaryButton.navy` | `AppColors` (`lib/theme/app_colors.dart`) — 175 pemakaian di 23 file | 362 ✅ | `469ba09` `refactor(p9): form Tambah/Edit lewat showHabitFormSheet (langkah C) & palet warna AppColors (langkah D)` |

Catatan langkah A: tes penjaga yang baru langsung menemukan salinan yang terlewat di `ProfileRepository.saveErrorMessage` (tes ulang pertama gagal 1). `errorText()` lalu dipindah dari `app_snackbar.dart` (file UI) ke `utils/error_text.dart`, agar repository bisa memakainya tanpa bergantung pada UI. Tes ulang kedua lulus 358.

Catatan langkah C & D: kedua langkah tetap dites terpisah (C → 361 lulus, D → 362 lulus). Namun saat commit langkah C dibuat, file langkah D sudah ada di disk sehingga ikut masuk ke commit yang sama (`469ba09`). Karena beberapa file berisi perubahan C dan D sekaligus, commit tidak dipecah; pesannya diubah (`git commit --amend`, sebelum push) agar menyebut kedua langkah. Dokumen ini sendiri di-commit pada `a4dee78`. Pelajaran: `git add -A` hanya setelah tes ulang satu langkah, sebelum langkah berikutnya ditulis.

Semua langkah tidak mengubah perilaku atau tampilan aplikasi. Kunci widget (`Key`) yang dipakai tes tidak berubah, nilai warna sama persis, dan 352 tes lama tetap lulus.

## 3. Tes Penjaga Refactor — `test/refactor_guard_test.dart` (10 tes)

Tes ini membaca seluruh file `lib/` dan gagal jika pola lama muncul kembali:

| Grup | Yang dicek |
| --- | --- |
| Tanpa duplikasi | `replaceFirst('Exception: '` hanya ada di `utils/error_text.dart`, dan `errorText()` bekerja |
| Form rutinitas (B) | Form Tambah & Edit tidak punya `_inputDecoration` / warna label sendiri, memakai `HabitSheetHeader` + `HabitFieldLabel`; tombol simpan Tambah/Edit/Refleksi memakai `PrimaryButton` tanpa spinner sendiri |
| Membuka form (C) | Tidak ada `showModalBottomSheet` yang merakit sheet Tambah/Edit sendiri; `EditHabitBottomSheet.show` dipakai di 3 tempat |
| Warna (D) | Kode warna utama hanya ada di `AppColors`; tidak ada `static const _navy/_lime` |
| Tanggung jawab Profil | `ProfileForm` tanpa Supabase/SharedPreferences/`RegExp` dan memakai `Validators`; `Validators` tanpa UI/API; `ProfileRepository` tanpa UI/`Validators` dan berisi request `.from(tableName)`; `Supabase.instance.client.auth` hanya di `AuthService` |

## 4. Hasil Pengujian Akhir

| Pemeriksaan | Hasil |
| --- | --- |
| `flutter analyze` | No issues found! (ran in 9.8s) |
| `flutter test` | 00:23 +362: All tests passed! |

## 5. Bukti di HP (setelah refactor)

| Menu tekan lama (langkah C) | Form Edit (langkah B & C) |
| --- | --- |
| ![Menu tekan lama](gambar_dokumentasi-p9/p9_menu_tekan_lama.jpg) | ![Form Edit](gambar_dokumentasi-p9/p9_form_edit.jpg) |
| Menu Refleksi / Edit / Hapus tetap muncul; **Edit Kebiasaan** kini memanggil `EditHabitBottomSheet.show`. | Form Edit tampil sama seperti sebelum refactor; kepala sheet, label, dan gaya kolom kini dari `habit_form_parts.dart`. |
