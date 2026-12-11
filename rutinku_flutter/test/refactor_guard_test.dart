import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/widgets/app_snackbar.dart';

/// Pertemuan 9 — penjaga refactor: memastikan kode yang sudah dipusatkan
/// tidak diduplikasi lagi dan setiap lapisan tetap pada tanggung jawabnya.
/// Tes membaca isi file di `lib/`, jadi gagal begitu pola lama muncul lagi.
void main() {
  /// Semua file Dart di `lib/` → isinya (path memakai `/`).
  final sources = <String, String>{
    for (final file in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart')))
      file.path.replaceAll(r'\', '/'): file.readAsStringSync(),
  };

  /// File yang memuat [pattern], kecuali yang ada di [allowed].
  List<String> filesContaining(Pattern pattern, {Set<String> allowed = const {}}) =>
      sources.entries
          .where((e) => !allowed.contains(e.key) && e.value.contains(pattern))
          .map((e) => e.key)
          .toList();

  test('lib/ terbaca', () => expect(sources, isNotEmpty));

  group('Tanpa duplikasi', () {
    test('awalan "Exception: " hanya dibuang di errorText()', () {
      expect(
        filesContaining("replaceFirst('Exception: '",
            allowed: {'lib/utils/error_text.dart'}),
        isEmpty,
      );
      expect(errorText(Exception('Gagal menyimpan')), 'Gagal menyimpan');
      expect(errorText('teks biasa'), 'teks biasa');
    });
  });

  group('Tanpa duplikasi — form rutinitas (langkah B)', () {
    const sheets = [
      'lib/widgets/add_habit_bottom_sheet.dart',
      'lib/widgets/edit_habit_bottom_sheet.dart',
    ];

    test('gaya input, label & kepala sheet diambil dari habit_form_parts', () {
      for (final path in sheets) {
        final sheet = sources[path]!;
        expect(sheet, isNot(contains('InputDecoration _inputDecoration')),
            reason: path);
        expect(sheet, isNot(contains('Color(0xFF334155)')), reason: path);
        expect(sheet, contains('HabitSheetHeader('), reason: path);
        expect(sheet, contains('HabitFieldLabel('), reason: path);
      }
    });

    test('tombol simpan dengan loading = PrimaryButton (bukan salinan)', () {
      for (final path in [...sheets, 'lib/widgets/reflection_bottom_sheet.dart']) {
        final sheet = sources[path]!;
        expect(sheet, contains('PrimaryButton('), reason: path);
        expect(sheet, isNot(contains('CircularProgressIndicator(')),
            reason: path);
      }
    });
  });

  group('Pemisahan tanggung jawab (fitur Profil)', () {
    String src(String path) => sources[path]!;

    test('ProfileForm: hanya input & status UI', () {
      final form = src('lib/widgets/profile_form.dart');
      // Tidak bicara langsung ke API / penyimpanan.
      expect(form, isNot(contains('package:supabase')));
      expect(form, isNot(contains('SharedPreferences')));
      expect(form, isNot(contains('ProfileRepository(')));
      // Tidak menulis aturan input sendiri: semua lewat Validators.
      expect(form, isNot(contains('RegExp(')));
      expect(form, contains('Validators.validateName'));
      expect(form, contains('Validators.validatePhone'));
    });

    test('Validators: aturan input murni (tanpa UI / API)', () {
      final rules = src('lib/utils/validators.dart');
      expect(rules, isNot(contains("package:flutter/material.dart")));
      expect(rules, isNot(contains('package:supabase')));
      expect(rules, isNot(contains('SharedPreferences')));
    });

    test('ProfileRepository: request API & cache, tanpa UI / validasi', () {
      final repo = src('lib/repositories/profile_repository.dart');
      expect(repo, isNot(contains("package:flutter/material.dart")));
      expect(repo, isNot(contains('utils/validators.dart')));
      expect(repo, contains(".from(tableName)"));
    });

    test('layar tidak memanggil Supabase Auth langsung (lewat AuthService)', () {
      expect(
        filesContaining('Supabase.instance.client.auth',
            allowed: {'lib/services/auth_service.dart'}),
        isEmpty,
      );
    });
  });
}
