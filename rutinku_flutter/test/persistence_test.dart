import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/models/habit_model.dart';
import 'package:rutinku_flutter/repositories/habit_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pertemuan 5 — Local Data & Persistence.
/// "Restart aplikasi" disimulasikan dengan membuat instance HabitRepository
/// baru: tidak ada data di memori, semua dibaca ulang dari SharedPreferences.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<List<HabitModel>> afterRestart() => HabitRepository().fetchHabits();

  test('CRUD lengkap tetap tersimpan setelah aplikasi dibuka ulang', () async {
    // CREATE
    await HabitRepository().addHabit(
      'Minum Air',
      category: 'Kesehatan',
      targetValue: 8,
      unit: 'gelas',
      scheduledDays: [1, 3, 5],
    );

    // READ (setelah restart)
    var habits = await afterRestart();
    expect(habits, hasLength(1));
    final id = habits.single.id;
    expect(habits.single.title, 'Minum Air');
    expect(habits.single.unit, 'gelas');
    expect(habits.single.scheduledDays, [1, 3, 5]);

    // UPDATE (setelah restart)
    await HabitRepository().updateHabit(
      id,
      'Minum 2L Air',
      'Kesehatan',
      '',
      targetValue: 8,
      unit: 'gelas',
      scheduledDays: const [],
    );
    habits = await afterRestart();
    expect(habits.single.title, 'Minum 2L Air');
    expect(habits.single.isDaily, isTrue);

    // DELETE (setelah restart)
    await HabitRepository().deleteHabit(id);
    expect(await afterRestart(), isEmpty);
  });

  test('riwayat check-in, progres, mood & catatan ikut tersimpan', () async {
    final today = DateTime(2026, 12, 11);
    final repo = HabitRepository(clock: () => today);
    await repo.addHabit('Baca Buku', targetValue: 3);
    final id = (await repo.fetchHabits()).single.id;

    await repo.incrementHabitProgress(id, today);
    await repo.updateRecordDetails(id, today, mood: '😊', note: 'Bab 2 selesai');

    final record = (await afterRestart()).single.getRecordOn(today)!;
    expect(record.currentValue, 1);
    expect(record.mood, '😊');
    expect(record.note, 'Bab 2 selesai');
  });

  test('disimpan sebagai satu string JSON di kunci rutinku_habits', () async {
    await HabitRepository().addHabit('Olahraga');

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(HabitRepository.storageKey);
    expect(raw, isNotNull);
    expect(raw, contains('"title":"Olahraga"'));
  });

  test('data versi lama (tanpa field baru) tetap terbaca', () async {
    SharedPreferences.setMockInitialValues({
      HabitRepository.storageKey:
          '[{"id":"lama","title":"Jalan Pagi","completedDates":["2026-12-10"]}]',
    });

    final habit = (await afterRestart()).single;
    expect(habit.title, 'Jalan Pagi');
    expect(habit.targetValue, 1);
    expect(habit.isDaily, isTrue);
    expect(habit.isCompletedOn(DateTime(2026, 12, 10)), isTrue);
  });
}
