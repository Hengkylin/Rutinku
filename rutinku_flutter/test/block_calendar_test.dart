import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/services/analytics_service.dart';
import 'package:rutinku_flutter/utils/date_id.dart';
import 'package:rutinku_flutter/widgets/blocks/block_calendar.dart';

import 'support/app_harness.dart';

void main() {
  final today = DateId.only(testNow);
  final days = [
    for (var i = 27; i >= 0; i--)
      DaySummary(date: DateId.shift(today, -i), scheduled: 4, done: i % 5),
  ];

  Future<List<DateTime>> pump(
    WidgetTester tester, {
    bool reduceMotion = true,
  }) async {
    final picked = <DateTime>[];
    var selected = today;
    await tester.pumpWidget(harness(
      reduceMotion: reduceMotion,
      Scaffold(
        body: Center(
          child: SizedBox(
            width: 360,
            height: 260,
            child: StatefulBuilder(
              builder: (context, setState) => BlockCalendar(
                days: days,
                selected: selected,
                onSelected: (day) {
                  picked.add(day);
                  setState(() => selected = day);
                },
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return picked;
  }

  test('kalimat per hari: kosong, sebagian, semua', () {
    String of(int scheduled, int done) => BlockCalendar.describe(
        DaySummary(date: today, scheduled: scheduled, done: done), today);
    expect(of(0, 0), 'Hari ini: tidak ada jadwal');
    expect(of(5, 3), 'Hari ini: 3 dari 5 selesai');
    expect(of(5, 5), 'Hari ini: 5 rutinitas, semua selesai');
  });

  testWidgets('tombol panah memilih hari dan berhenti di tepi', (tester) async {
    final picked = await pump(tester);
    Focus.of(tester.element(find.descendant(
      of: find.byType(BlockCalendar),
      matching: find.byType(GestureDetector),
    ))).requestFocus();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight); // sudah hari ini
    expect(picked, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(picked, [DateId.shift(today, -1), DateId.shift(today, -8)]);
  });

  testWidgets('mengetuk balok memilih satu dari 28 hari', (tester) async {
    final picked = await pump(tester);
    await tester.tapAt(tester.getCenter(find.byType(BlockCalendar)));
    await tester.pump();
    expect(picked, hasLength(1));
    expect(days.map((d) => d.date), contains(picked.single));
  });

  testWidgets('pembaca layar mendapat nilai hari dan bisa menggesernya',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    final node = tester.getSemantics(
      find.bySemanticsLabel('Kalender balok, 28 hari terakhir'),
    );
    expect(node.value, 'Hari ini: 0 dari 4 selesai');
    expect(node.decreasedValue, 'Kemarin: 1 dari 4 selesai');
    handle.dispose();
  });

  testWidgets('memutar papan berhenti sendiri; diam bila gerakan dikurangi',
      (tester) async {
    await pump(tester, reduceMotion: false);
    await tester.fling(find.byType(BlockCalendar), const Offset(-120, 0), 900);
    // Tidak ada animasi tanpa akhir: pumpAndSettle selesai.
    await tester.pumpAndSettle();

    await pump(tester);
    await tester.fling(find.byType(BlockCalendar), const Offset(-120, 0), 900);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
