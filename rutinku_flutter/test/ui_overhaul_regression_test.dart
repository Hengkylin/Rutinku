import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/models/habit_model.dart';
import 'package:rutinku_flutter/screens/calendar_screen.dart';
import 'package:rutinku_flutter/screens/dashboard_screen.dart';
import 'package:rutinku_flutter/services/analytics_service.dart';
import 'package:rutinku_flutter/utils/date_id.dart';
import 'package:rutinku_flutter/utils/mood.dart';
import 'package:rutinku_flutter/widgets/blocks/block_calendar.dart';
import 'package:rutinku_flutter/widgets/blocks/block_figure.dart';
import 'package:rutinku_flutter/widgets/reflection_bottom_sheet.dart';

import 'support/app_harness.dart';

/// Bug yang ditemukan dan diperbaiki saat rombak tampilan. Setiap tes gagal
/// pada kode sebelum perbaikan.
void main() {
  final today = DateId.only(testNow);

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('Hitungan', () {
    HabitModel createdOn(DateTime day) =>
        HabitModel(id: '${day.millisecondsSinceEpoch}', title: 'Baru');

    test('hari sebelum rutinitas dibuat bukan kegagalan', () {
      final habit = createdOn(DateId.shift(testNow, -2));
      final tally = AnalyticsService([habit], now: testNow)
          .tally(habit, startDaysAgo: 0, days: 28);
      expect(tally.scheduled, 3);
    });

    test('jam HP dimundurkan: rutinitas tetap terhitung hari ini', () {
      final service =
          AnalyticsService([createdOn(DateId.shift(testNow, 5))], now: testNow);
      expect(service.daySummary(today).scheduled, 1);
      expect(service.daySummary(DateId.shift(today, -1)).scheduled, 0);
    });

    test('libur tidak masuk hitungan hari itu', () {
      final habit = HabitModel(id: 'a', title: 'A', records: [
        HabitRecord(date: DateId.key(today), status: 'rest'),
      ]);
      expect(
        AnalyticsService([habit], now: testNow).daySummary(today).isEmpty,
        isTrue,
      );
    });

    test('rutinitas bertarget yang dilewati tidak lagi terhitung selesai', () {
      final air = testHabit('1', 'Air', doneAgo: [0], target: 8);
      expect(air.isCompletedOn(today), isTrue);
      for (final status in ['skipped', 'rest']) {
        expect(
          air.withRecordDetails(today, status: status).isCompletedOn(today),
          isFalse,
          reason: status,
        );
      }
    });

    test('suasana hati dan catatan bisa dikosongkan lagi', () {
      final habit = testHabit('1', 'A').withRecordDetails(today,
          mood: 'happy', note: 'enak');
      final cleared =
          habit.withRecordDetails(today, clearMood: true, clearNote: true);
      expect(habit.getRecordOn(today)?.mood, 'happy');
      expect(cleared.getRecordOn(today)?.mood, isNull);
      expect(cleared.getRecordOn(today)?.note, isNull);
    });
  });

  group('Dashboard', () {
    testWidgets('ketuk kartu membuka menu; refleksi terbuka dan tersimpan',
        (tester) async {
      phone(tester);
      seedHabits([testHabit('1', 'Lari Pagi')]);
      await tester.pumpWidget(harness(reduceMotion: true, const DashboardScreen()));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Lari Pagi'));
      await tester.tap(find.text('Lari Pagi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catat Refleksi / Status'));
      await tester.pumpAndSettle();
      expect(find.byType(ReflectionBottomSheet), findsOneWidget);
      expect(find.text('Kamis, 26 November 2026'), findsOneWidget);

      // Menulis catatan saja tidak menandai rutinitas selesai.
      await tester.enterText(
          find.byKey(const Key('reflection_note_field')), 'hujan');
      await tester.ensureVisible(find.byKey(const Key('reflection_save_button')));
      await tester.tap(find.byKey(const Key('reflection_save_button')));
      await tester.pumpAndSettle();
      final stored = (await storedHabits()).single;
      expect(stored.getRecordOn(today)?.note, 'hujan');
      expect(stored.isCompletedOn(today), isFalse);
    });

    testWidgets('"Batal" setelah hapus mengembalikan ke posisi semula',
        (tester) async {
      phone(tester);
      seedHabits([for (final t in ['A1', 'B2', 'C3']) testHabit(t, t)]);
      await tester.pumpWidget(harness(reduceMotion: true, const DashboardScreen()));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('B2'));
      await tester.tap(find.text('B2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus Kebiasaan'));
      await tester.pumpAndSettle();
      expect((await storedHabits()).map((h) => h.title), ['A1', 'C3']);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect((await storedHabits()).map((h) => h.title), ['A1', 'B2', 'C3']);
    });

    testWidgets('balok hari ini sama dengan angka besar di atasnya',
        (tester) async {
      phone(tester);
      seedHabits([
        testHabit('1', 'A', doneAgo: [0]),
        testHabit('2', 'B'),
        testHabit('3', 'C', days: [1]), // Senin saja, bukan hari ini
      ]);
      await tester.pumpWidget(harness(reduceMotion: true, const DashboardScreen()));
      await tester.pumpAndSettle();
      final scene = tester.widget<BlockCalendar>(find.byType(BlockCalendar));
      expect((scene.days.last.done, scene.days.last.scheduled), (1, 2));
      expect(find.text('1 dari 2'), findsOneWidget);
    });

    testWidgets('meliburkan satu rutinitas mengurangi target di semua angka',
        (tester) async {
      phone(tester);
      seedHabits([
        testHabit('1', 'A', doneAgo: [0]),
        testHabit('2', 'B')
            .withRecordDetails(today, status: 'rest', mood: Mood.options.first.value),
      ]);
      await tester.pumpWidget(harness(reduceMotion: true, const DashboardScreen()));
      await tester.pumpAndSettle();
      expect(find.text('1 dari 1'), findsOneWidget);
      expect(find.text('semua selesai hari ini'), findsOneWidget);
      final scene = tester.widget<BlockCalendar>(find.byType(BlockCalendar));
      expect((scene.days.last.done, scene.days.last.scheduled), (1, 1));
      expect(find.text('Diliburkan'), findsOneWidget);
      expect(find.text('Senang'), findsOneWidget);
    });
  });

  group('Kalender', () {
    Future<void> pumpCalendar(WidgetTester tester, HabitModel habit) async {
      phone(tester);
      seedHabits([habit]);
      await tester.pumpWidget(harness(
        reduceMotion: true,
        const Scaffold(body: CalendarScreen()),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('nama hari dan bulan berbahasa Indonesia', (tester) async {
      await pumpCalendar(tester, testHabit('1', 'A'));
      expect(find.text('November 2026'), findsOneWidget);
      for (final day in DateId.daysShort) {
        expect(find.text(day), findsOneWidget);
      }
    });

    testWidgets('tanggal yang belum tiba tidak bisa di-check-in',
        (tester) async {
      await pumpCalendar(tester, testHabit('1', 'A'));
      await tester.tap(find.text('28'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('A'));
      await tester.tap(find.text('A'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('calendar_check_1')), findsNothing);
      expect(find.byType(ReflectionBottomSheet), findsNothing);
      expect((await storedHabits()).single.records, isEmpty);
    });

    testWidgets('rutinitas bertarget bertambah satu, bukan langsung selesai',
        (tester) async {
      await pumpCalendar(tester, testHabit('1', 'Air', target: 3));
      final check = find.byKey(const Key('calendar_check_1'));
      await tester.ensureVisible(check);
      await tester.tap(check);
      await tester.pumpAndSettle();
      expect(
        (await storedHabits()).single.getRecordOn(today)?.currentValue,
        1,
      );
    });

    testWidgets('berpindah bulan lalu kembali dengan "Hari ini"',
        (tester) async {
      await pumpCalendar(tester, testHabit('1', 'A'));
      await tester.tap(find.byKey(const Key('calendar_next')));
      await tester.pumpAndSettle();
      expect(find.text('Desember 2026'), findsOneWidget);
      await tester.tap(find.byKey(const Key('calendar_today_button')));
      await tester.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);
    });
  });

  testWidgets('gambar balok di dialog memakai ukurannya sendiri dan tidak '
      'menimpa judul', (tester) async {
    await tester.pumpWidget(
      harness(
        const AlertDialog(
          icon: BlockFigure.icon(Icons.mail_outline, size: 96),
          title: Text('Judul dialog'),
          content: Text('Isi dialog yang cukup panjang untuk melebarkannya.'),
        ),
        reduceMotion: true,
      ),
    );

    final figure = find.descendant(
      of: find.byType(BlockFigure),
      matching: find.byType(CustomPaint),
    );
    expect(tester.getSize(figure).width, 96);
    expect(
      tester.getRect(figure).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('Judul dialog')).top),
    );
  });
}
