import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/models/habit_model.dart';
import 'package:rutinku_flutter/notifiers/habit_notifier.dart';
import 'package:rutinku_flutter/repositories/habit_repository.dart';
import 'package:rutinku_flutter/services/analytics_service.dart';
import 'package:rutinku_flutter/utils/date_id.dart';
import 'package:rutinku_flutter/widgets/blocks/week_blocks.dart';
import 'package:rutinku_flutter/widgets/reflection_bottom_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

/// Repository asli yang gagal menyimpan check-in untuk [failing].
class FlakyRepository extends HabitRepository {
  FlakyRepository(this.failing)
      : super(
          notificationService: FakeNotificationService(),
          clock: () => testNow,
        );

  final Set<String> failing;

  @override
  Future<void> toggleCheckIn(String id, DateTime date) async {
    if (!failing.contains(id)) {
      await Future<void>.delayed(const Duration(milliseconds: 15));
      return super.toggleCheckIn(id, date);
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
    throw Exception('disk penuh');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final today = DateId.only(testNow);

  group('Rollback check-in yang gagal', () {
    Future<(ProviderContainer, HabitNotifier)> start(
        Set<String> failing) async {
      seedHabits([for (final id in ['a', 'b', 'c']) testHabit(id, id)]);
      final c = ProviderContainer(overrides: [
        habitRepositoryProvider.overrideWithValue(FlakyRepository(failing)),
      ]);
      addTearDown(c.dispose);
      c.listen(habitNotifierProvider, (_, _) {});
      await c.read(habitNotifierProvider.future);
      return (c, c.read(habitNotifierProvider.notifier));
    }

    Set<String> done(List<HabitModel> habits) => {
          for (final h in habits)
            if (h.isCompletedOn(today)) h.id,
        };

    Future<void> expectDone(ProviderContainer c, Set<String> ids) async {
      expect(done(await storedHabits()), ids, reason: 'tersimpan');
      expect(done(c.read(habitNotifierProvider).value!), ids, reason: 'layar');
    }

    test('A gagal, B berhasil -> centang B tetap di layar', () async {
      final (c, n) = await start({'a'});
      final a = expectLater(n.toggleCheckIn('a', today), throwsException);
      await Future.wait([a, n.toggleCheckIn('b', today)]);
      await expectDone(c, {'b'});

      // Ketukan berikutnya pada B membatalkan centang di kedua tempat.
      await n.toggleCheckIn('b', today);
      await expectDone(c, {});
    });

    test('A dan B gagal bersamaan -> tidak ada centang palsu', () async {
      final (c, n) = await start({'a', 'b'});
      await Future.wait([
        expectLater(n.toggleCheckIn('a', today), throwsException),
        expectLater(n.toggleCheckIn('b', today), throwsException),
      ]);
      await expectDone(c, {});
    });

    test('ketukan baru saat layar dibaca ulang tidak hilang', () async {
      final (c, n) = await start({'a'});
      final b = n.toggleCheckIn('b', today);
      final a = expectLater(n.toggleCheckIn('a', today), throwsException);
      await b;
      await Future.wait([a, n.toggleCheckIn('c', today)]);
      await expectDone(c, {'b', 'c'});
    });

    test('menambah rutinitas saat check-in berjalan: keduanya tampil',
        () async {
      final (c, n) = await start({});
      await Future.wait([
        n.toggleCheckIn('a', today),
        n.addHabit('Rutinitas baru'),
      ]);
      await expectDone(c, {'a'});
      expect(c.read(habitNotifierProvider).value, hasLength(4));
    });

    test('daftar dimuat ulang saat check-in berjalan: centang tetap tampil',
        () async {
      final (c, n) = await start({});
      final a = n.toggleCheckIn('a', today);
      c.invalidate(habitNotifierProvider);
      await c.read(habitNotifierProvider.future);
      await a;
      await expectDone(c, {'a'});
    });
  });

  group('replaceAll', () {
    test('tidak menimpa data yang sudah berubah sejak dibaca', () async {
      seedHabits([testHabit('a', 'A')]);
      final repo = FlakyRepository({});
      final prefs = await SharedPreferences.getInstance();
      final before = prefs.getString(HabitRepository.storageKey);
      final cloud = [testHabit('x', 'X')];

      final write = repo.incrementHabitProgress('a', today);
      expect(await repo.replaceAll(cloud, expectedJson: before), isFalse);
      await write;
      expect((await storedHabits()).single.isCompletedOn(today), isTrue);

      final now = prefs.getString(HabitRepository.storageKey);
      expect(await repo.replaceAll(cloud, expectedJson: now), isTrue);
      expect((await storedHabits()).single.id, 'x');
    });
  });

  group('Target harian diubah', () {
    Future<HabitModel> update(HabitModel habit, int target) async {
      seedHabits([habit]);
      await HabitRepository(
        notificationService: FakeNotificationService(),
        clock: () => testNow,
      ).updateHabit(habit.id, habit.title, '', '', targetValue: target);
      return (await storedHabits()).single;
    }

    double rate(HabitModel habit) => AnalyticsService([habit], now: today)
        .completionRate(habit, startDaysAgo: 0, days: 7);

    final tenDays = List.generate(10, (i) => i);

    test('1 menjadi 8: hari yang sudah dicentang tetap selesai', () async {
      final habit = await update(testHabit('1', 'A', doneAgo: tenDays), 8);
      expect(habit.targetValue, 8);
      expect(habit.streakCountOn(today), 10);
      expect(rate(habit), 100);
      expect(habit.getRecordOn(today)?.currentValue, 8);

      // Kembali ke 1 pun tidak mengubah riwayat.
      expect((await update(habit, 1)).streakCountOn(today), 10);
    });

    test('1 menjadi 8: hari yang belum selesai tetap belum selesai', () async {
      final yesterday = DateId.shift(today, -1);
      final habit = testHabit('1', 'A')
          .withRecordDetails(today, status: 'pending', note: 'x')
          .withRecordDetails(yesterday, status: 'rest');
      final updated = await update(habit, 8);
      expect(updated.isCompletedOn(today), isFalse);
      expect(updated.getRecordOn(today)?.currentValue, 0);
      expect(updated.isRestOn(yesterday), isTrue);
    });

    test('4 menjadi 8: angka yang tercatat tidak dikarang', () async {
      final habit =
          await update(testHabit('1', 'A', doneAgo: tenDays, target: 4), 8);
      expect(habit.getRecordOn(today)?.currentValue, 4);
      expect(habit.isCompletedOn(today), isFalse);
    });
  });

  group('Label WeekBlocks sama dengan Analitik', () {
    Future<void> expectLabel(
        WidgetTester tester, HabitModel habit, String label) async {
      await tester.pumpWidget(harness(WeekBlocks(habit: habit, today: today)));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('7 hari terakhir: $label'), findsOneWidget);
    }

    testWidgets('hari libur bukan target', (tester) async {
      final habit = testHabit('1', 'A', doneAgo: [0, 1, 2, 3, 4, 5])
          .withRecordDetails(DateId.shift(today, -6), status: 'rest');
      await expectLabel(tester, habit, '6 dari 6 hari terjadwal selesai');
    });

    testWidgets('hari sebelum rutinitas dibuat bukan target', (tester) async {
      final id = '${testNow.millisecondsSinceEpoch}';
      await expectLabel(tester, testHabit(id, 'A', doneAgo: [0]),
          '1 dari 1 hari terjadwal selesai');
    });

    testWidgets('semua hari libur', (tester) async {
      var habit = testHabit('1', 'A');
      for (var i = 0; i < 7; i++) {
        habit = habit.withRecordDetails(DateId.shift(today, -i), status: 'rest');
      }
      await expectLabel(tester, habit, 'tidak ada hari terjadwal');
    });
  });

  group('Teks status di sheet refleksi', () {
    Future<void> open(WidgetTester tester, HabitModel habit) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      seedHabits([habit]);
      await tester.pumpWidget(harness(
        Scaffold(body: ReflectionBottomSheet(habit: habit, date: today)),
      ));
      await tester.pumpAndSettle();
    }

    String hint(WidgetTester tester) => tester
        .widget<Text>(find.byKey(const Key('reflection_status_hint')))
        .data!;

    testWidgets('belum ada status', (tester) async {
      await open(tester, testHabit('1', 'A'));
      expect(hint(tester), 'Belum dipilih. Catatan tetap bisa disimpan.');
    });

    for (final (name, habit, segment, text) in [
      (
        'target angka',
        testHabit('1', 'A', doneAgo: [0], target: 8),
        'Selesai',
        'Tanda selesai akan dihapus dan progres kembali ke 0.',
      ),
      (
        'check-in biasa',
        testHabit('1', 'A', doneAgo: [0]),
        'Selesai',
        'Tanda selesai akan dihapus.',
      ),
      (
        'libur',
        testHabit('1', 'A').withRecordDetails(today, status: 'rest'),
        'Libur',
        'Status akan dihapus. Rutinitas kembali belum dikerjakan.',
      ),
    ]) {
      testWidgets('status dimatikan memberi tahu akibatnya: $name',
          (tester) async {
        await open(tester, habit);
        await tester.tap(find.text(segment));
        await tester.pumpAndSettle();
        expect(hint(tester), text);
      });
    }
  });
}
