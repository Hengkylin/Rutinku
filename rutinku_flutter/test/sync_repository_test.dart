import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rutinku_flutter/models/habit_model.dart';
import 'package:rutinku_flutter/repositories/sync_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

/// Pertemuan 6: pengujian lapisan repository API (Supabase `user_data`)
/// tanpa server. Pemetaan respons diuji langsung lewat
/// `SyncRepository.habitsStringFromRow` dan `SyncRepository.parseHabits`,
/// yang dipakai persis oleh `fetchHabitsFromCloud` & `restoreHabitsFromCloud`.
void main() {
  final validJson =
      '[${HabitModel(id: 'h1', title: 'Minum Air', targetValue: 8).toJson()}]';

  group('parseHabits (respons -> model)', () {
    test('JSON valid dari backend menjadi daftar HabitModel', () {
      final habits = SyncRepository.parseHabits(validJson);
      expect(habits, hasLength(1));
      expect(habits.single.title, 'Minum Air');
      expect(habits.single.targetValue, 8);
    });

    test('data kosong ("[]" atau string kosong) menjadi list kosong', () {
      expect(SyncRepository.parseHabits('[]'), isEmpty);
      expect(SyncRepository.parseHabits('   '), isEmpty);
    });

    test('JSON rusak melempar FormatException', () {
      expect(
        () => SyncRepository.parseHabits('[{"id": "h1", "title": '),
        throwsFormatException,
      );
    });

    test('JSON bukan list melempar FormatException', () {
      expect(
        () => SyncRepository.parseHabits('{"id": "h1"}'),
        throwsFormatException,
      );
    });

    test('isi item tidak sesuai model (title berupa angka) ditolak', () {
      expect(
        () => SyncRepository.parseHabits('[{"id": "h1", "title": 123}]'),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('habitsStringFromRow (baris tabel user_data)', () {
    test('belum pernah backup (baris/field kosong) -> null', () {
      expect(SyncRepository.habitsStringFromRow(null), isNull);
      expect(
        SyncRepository.habitsStringFromRow({'sync_data': <String, dynamic>{}}),
        isNull,
      );
    });

    test('habits berupa string JSON atau array JSONB sama-sama terbaca', () {
      final fromString = SyncRepository.habitsStringFromRow({
        'sync_data': {'habits': validJson},
      });
      final fromArray = SyncRepository.habitsStringFromRow({
        'sync_data': {
          'habits': [
            {'id': 'h1', 'title': 'Minum Air'},
          ],
        },
      });
      expect(SyncRepository.parseHabits(fromString!).single.id, 'h1');
      expect(SyncRepository.parseHabits(fromArray!).single.title, 'Minum Air');
    });

    test('format sync_data / habits rusak melempar FormatException', () {
      expect(
        () => SyncRepository.habitsStringFromRow({'sync_data': 'rusak'}),
        throwsFormatException,
      );
      expect(
        () => SyncRepository.habitsStringFromRow({
          'sync_data': {'habits': 42},
        }),
        throwsFormatException,
      );
    });
  });

  group('Request tanpa sesi login', () {
    late SyncRepository repository;

    setUp(() {
      final client = MockSupabaseClient();
      final auth = MockGoTrueClient();
      when(() => client.auth).thenReturn(auth);
      when(() => auth.currentUser).thenReturn(null);
      repository = SyncRepository(client: client);
    });

    test('fetch ditolak dengan pesan jelas sebelum memanggil server', () {
      expect(
        repository.fetchHabitsFromCloud,
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'pesan', contains('belum login'))),
      );
    });

    test('backup ditolak dengan pesan jelas sebelum memanggil server', () {
      expect(
        repository.backupHabitsToCloud,
        throwsA(isA<Exception>().having(
            (e) => e.toString(), 'pesan', contains('belum login'))),
      );
    });
  });
}
