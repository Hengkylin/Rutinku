import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rutinku_flutter/models/habit_model.dart';
import 'package:rutinku_flutter/notifiers/habit_notifier.dart';
import 'package:rutinku_flutter/notifiers/sync_notifier.dart';
import 'package:rutinku_flutter/repositories/habit_repository.dart';
import 'package:rutinku_flutter/services/notification_service.dart';
import 'package:rutinku_flutter/widgets/edit_habit_bottom_sheet.dart';
import 'package:rutinku_flutter/widgets/habit_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_sync_test.dart';

class MockNotificationService extends Mock implements NotificationService {}

/// Project review (Pertemuan 13): bug yang ditemukan, perbaikannya, dan
/// fitur kecil koreksi progres.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final today = DateTime(2026, 12, 11, 9);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  HabitModel progressive(int value, {String status = 'pending'}) => HabitModel(
        id: 'air',
        title: 'Minum Air',
        targetValue: 3,
        unit: 'gelas',
        records: [
          HabitRecord(date: '2026-12-11', status: status, currentValue: value),
        ],
      );

  // ---------------------------------------------------------------------------
  // Fitur kecil: koreksi progres (-1)
  // ---------------------------------------------------------------------------
  group('Fitur: kurangi progres rutinitas bertarget', () {
    test('progres 2 → 1, status tetap pending', () {
      final h = progressive(2).decrementProgress(today);
      expect(h.getRecordOn(today)!.currentValue, 1);
      expect(h.getRecordOn(today)!.status, 'pending');
    });

    test('dari target tercapai: kembali belum selesai', () {
      final done = progressive(3, status: 'completed');
      expect(done.isCompletedOn(today), isTrue);

      final h = done.decrementProgress(today);
      expect(h.getRecordOn(today)!.currentValue, 2);
      expect(h.getRecordOn(today)!.status, 'pending');
      expect(h.isCompletedOn(today), isFalse);
    });

    test('progres 0 atau tanpa record: tidak berubah (identical)', () {
      final zero = progressive(0);
      expect(identical(zero.decrementProgress(today), zero), isTrue);
      final none = HabitModel(id: 'x', title: 'Baca', targetValue: 3);
      expect(identical(none.decrementProgress(today), none), isTrue);
    });

    test('mood, catatan & foto tidak hilang saat dikurangi', () {
      final h = HabitModel(
        id: 'air',
        title: 'Minum Air',
        targetValue: 3,
        records: [
          HabitRecord(
            date: '2026-12-11',
            status: 'pending',
            currentValue: 2,
            mood: 'senang',
            note: 'segar',
            momentImagePath: '/foto.jpg',
          ),
        ],
      ).decrementProgress(today);
      final r = h.getRecordOn(today)!;
      expect([r.mood, r.note, r.momentImagePath], ['senang', 'segar', '/foto.jpg']);
    });

    test('repository menyimpan pengurangan progres', () async {
      final repo = HabitRepository(clock: () => today);
      await repo.addHabit('Minum Air', targetValue: 3);
      final id = (await repo.fetchHabits()).single.id;
      await repo.incrementHabitProgress(id, today);
      await repo.incrementHabitProgress(id, today);

      await repo.decrementHabitProgress(id, today);

      final saved = (await repo.fetchHabits()).single;
      expect(saved.getRecordOn(today)!.currentValue, 1);
    });

    testWidgets('ketuk centang hijau mengurangi progres dan tombol [+] kembali',
        (tester) async {
      await tester.runAsync(
        () => HabitRepository().addHabit('Minum Air', targetValue: 2),
      );
      final id = (await tester.runAsync(() => HabitRepository().fetchHabits()))!
          .single
          .id;

      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(builder: (context, ref, _) {
              final habits = ref.watch(habitNotifierProvider).value ?? [];
              if (habits.isEmpty) return const SizedBox();
              return HabitCard(
                habit: habits.single,
                onToggle: () {},
                onOpenMenu: () {},
              );
            }),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byKey(Key('habit_increment_$id')));
        await tester.pumpAndSettle();
      }
      // Dialog hanya muncul saat target tercapai (ketukan kedua).
      await tester.tap(find.text('Lanjutkan'));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('habit_done_$id')), findsOneWidget);

      await tester.tap(find.byKey(Key('habit_done_$id')));
      await tester.pumpAndSettle();

      expect(find.text('1 dari 2'), findsOneWidget);
      expect(find.byKey(Key('habit_increment_$id')), findsOneWidget);
      expect(find.text('Progres dikurangi: 1 dari 2'), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------------------
  // Bug 1: pengingat tidak disusun ulang setelah restore / ganti akun
  // ---------------------------------------------------------------------------
  group('Bug: pengingat setelah data diganti dari luar', () {
    late MockNotificationService notifications;

    setUp(() {
      notifications = MockNotificationService();
      when(() => notifications.cancelAllReminders()).thenAnswer((_) async {});
      when(() => notifications.cancelReminder(any())).thenAnswer((_) async {});
      when(() => notifications.scheduleDailyReminder(
            id: any(named: 'id'),
            title: any(named: 'title'),
            body: any(named: 'body'),
            hour: any(named: 'hour'),
            minute: any(named: 'minute'),
            skipToday: any(named: 'skipToday'),
          )).thenAnswer((_) async {});
    });

    test('rescheduleAllReminders: alarm lama dibatalkan, rutinitas hasil '
        'restore dijadwalkan', () async {
      // Data "hasil restore" ditulis langsung ke penyimpanan, seperti
      // SyncRepository.restoreHabitsFromCloud.
      SharedPreferences.setMockInitialValues({
        HabitRepository.storageKey: '[{"id":"a","title":"Olahraga",'
            '"reminderTime":"06:30"},{"id":"b","title":"Baca"}]',
      });
      final repo = HabitRepository(
        notificationService: notifications,
        clock: () => today,
      );

      await repo.rescheduleAllReminders();

      verify(() => notifications.cancelAllReminders()).called(1);
      final captured = verify(() => notifications.scheduleDailyReminder(
            id: any(named: 'id'),
            title: captureAny(named: 'title'),
            body: any(named: 'body'),
            hour: captureAny(named: 'hour'),
            minute: captureAny(named: 'minute'),
            skipToday: any(named: 'skipToday'),
          )).captured;
      expect(captured, ['Waktunya RutinKu: Olahraga', 6, 30],
          reason: 'hanya rutinitas yang punya jam pengingat');
    });

    test('restore manual (SyncNotifier) menyusun ulang pengingat', () async {
      final repo = MockSyncRepository();
      when(() => repo.restoreHabitsFromCloud())
          .thenAnswer((_) async => [HabitModel(id: 'a', title: 'Olahraga')]);
      var resync = 0;
      final c = ProviderContainer(overrides: [
        syncRepositoryProvider.overrideWithValue(repo),
        reminderResyncProvider.overrideWithValue(() async => resync++),
      ]);
      addTearDown(c.dispose);

      expect(await c.read(syncNotifierProvider.notifier).restoreData(), 1);
      expect(resync, 1);
    });

    test('restore tetap berhasil walau penjadwalan pengingat gagal', () async {
      final repo = MockSyncRepository();
      when(() => repo.restoreHabitsFromCloud())
          .thenAnswer((_) async => [HabitModel(id: 'a', title: 'Olahraga')]);
      final c = ProviderContainer(overrides: [
        syncRepositoryProvider.overrideWithValue(repo),
        reminderResyncProvider
            .overrideWithValue(() async => throw Exception('izin ditolak')),
      ]);
      addTearDown(c.dispose);

      expect(await c.read(syncNotifierProvider.notifier).restoreData(), 1);
    });
  });

  // ---------------------------------------------------------------------------
  // Bug 2: edit rutinitas yang induknya (habit stacking) sudah dihapus
  // ---------------------------------------------------------------------------
  group('Bug: habit stacking dengan induk terhapus / melingkar', () {
    final a = HabitModel(id: 'a', title: 'Bangun pagi');
    final b = HabitModel(id: 'b', title: 'Minum air', parentHabitId: 'a');
    final c = HabitModel(id: 'c', title: 'Olahraga', parentHabitId: 'b');
    final d = HabitModel(id: 'd', title: 'Baca buku');

    test('pilihan induk tidak memuat diri sendiri dan turunannya', () {
      final options = EditHabitBottomSheet.parentOptionsFor(a, [a, b, c, d]);
      expect(options.map((h) => h.id), ['d'],
          reason: 'b & c turunan a: memilihnya membuat rantai melingkar');
      expect(
        EditHabitBottomSheet.parentOptionsFor(c, [a, b, c, d]).map((h) => h.id),
        ['a', 'b', 'd'],
      );
    });

    test('induk yang sudah dihapus dianggap tidak ditautkan', () {
      final orphan = HabitModel(id: 'x', title: 'Yoga', parentHabitId: 'hapus');
      final options = EditHabitBottomSheet.parentOptionsFor(orphan, [orphan, d]);
      expect(EditHabitBottomSheet.validParentId('hapus', options), isNull);
      expect(EditHabitBottomSheet.validParentId('d', options), 'd');
    });

    testWidgets('form edit terbuka tanpa error untuk induk yang sudah dihapus',
        (tester) async {
      final orphan = HabitModel(id: 'x', title: 'Yoga', parentHabitId: 'hapus');
      SharedPreferences.setMockInitialValues({
        HabitRepository.storageKey: '[${orphan.toJson()},${d.toJson()}]',
      });

      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: EditHabitBottomSheet(habit: orphan)),
        ),
      ));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Tidak ditautkan (Mandiri)'), findsOneWidget);
    });
  });
}
