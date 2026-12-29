import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/models/habit_model.dart';
import 'package:rutinku_flutter/screens/calendar_screen.dart';
import 'package:rutinku_flutter/screens/dashboard_screen.dart';
import 'package:rutinku_flutter/screens/main_screen.dart';
import 'package:rutinku_flutter/widgets/blocks/week_blocks.dart';
import 'package:rutinku_flutter/widgets/edit_habit_bottom_sheet.dart';
import 'package:rutinku_flutter/widgets/habit_card.dart';
import 'package:rutinku_flutter/widgets/reflection_bottom_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

/// Huruf tes bawaan jauh lebih lebar dari Roboto, jadi teks turun baris yang
/// tidak pernah terjadi di HP. Font aset aplikasi mewakili lebar sebenarnya.
Future<void> _loadFonts() async {
  for (final family in ['Roboto', 'RobotoCondensed']) {
    final loader = FontLoader(family);
    for (final weight in ['Regular', 'Bold']) {
      final bytes =
          await File('assets/fonts/RobotoCondensed-$weight.ttf').readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}

/// Kartu rutinitas yang ringkas dan menu yang memuat selebihnya.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  void screen(WidgetTester tester, double width, double height) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, height);
    addTearDown(tester.view.reset);
  }

  Finder byKey(String key) => find.byKey(Key(key));

  Future<void> pump(WidgetTester tester, List<HabitModel> habits) async {
    seedHabits(habits);
    await tester.pumpWidget(
      harness(reduceMotion: true, const DashboardScreen()),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester, String title) async {
    // Daftar dibangun saat digulir, jadi kartu di luar layar belum ada.
    await tester.scrollUntilVisible(
      find.text(title),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
  }

  testWidgets('kartu: progres, jam, dan hari beruntun dalam satu kartu pendek',
      (tester) async {
    screen(tester, 390, 844);
    await pump(tester, [
      testHabit('a', 'Bangun pagi', doneAgo: [0, 1, 2])
          .copyWith(reminderTime: '05:30'),
      testHabit('b', 'Minum air', target: 8, unit: 'gelas'),
    ]);
    expect(
      find.descendant(
        of: byKey('habit_streak_a'),
        matching: find.text('3 hari beruntun'),
      ),
      findsOneWidget,
    );
    expect(find.text('05:30'), findsOneWidget);
    expect(find.text('0 dari 8 gelas'), findsOneWidget);
    for (final card in find.byType(HabitCard).evaluate()) {
      expect(card.size!.height - HabitCard.gap, lessThanOrEqualTo(96));
    }
  });

  testWidgets('kartu tanpa keterangan apa pun tetap rapi', (tester) async {
    screen(tester, 390, 844);
    await pump(tester, [testHabit('a', 'Mandi')]);
    expect(find.text('Mandi'), findsOneWidget);
    expect(find.textContaining('beruntun'), findsNothing);
    expect(find.text('Tanpa pengingat'), findsNothing);
  });

  testWidgets('menu memuat balok 7 hari, foto, refleksi, edit, dan hapus',
      (tester) async {
    screen(tester, 390, 844);
    await pump(tester, [
      testHabit('a', 'Baca buku', doneAgo: [0, 1, 3, 10]),
    ]);
    await openMenu(tester, 'Baca buku');

    expect(find.byType(WeekBlocks), findsOneWidget);
    expect(find.text('3 dari 7 jadwal selesai, 7 hari terakhir'),
        findsOneWidget);
    expect(find.text('Simpan foto untuk hari ini'), findsOneWidget);
    expect(find.text('Hapus Kebiasaan'), findsOneWidget);

    await tester.tap(byKey('habit_edit_a'));
    await tester.pumpAndSettle();
    expect(find.byType(EditHabitBottomSheet), findsOneWidget);
  });

  testWidgets('Kalender: yang belum selesai tidak bergambar centang',
      (tester) async {
    screen(tester, 390, 1400);
    seedHabits([testHabit('a', 'Baca buku')]);
    await tester.pumpWidget(
      harness(reduceMotion: true, const Scaffold(body: CalendarScreen())),
    );
    await tester.pumpAndSettle();
    final button = byKey('calendar_check_a');
    final check = find.descendant(of: button, matching: find.byIcon(Icons.check));
    expect(button, findsOneWidget);
    expect(check, findsNothing);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(check, findsOneWidget);
  });

  testWidgets('menu: refleksi terbuka', (tester) async {
    screen(tester, 390, 844);
    await pump(tester, [testHabit('a', 'Baca buku')]);
    await openMenu(tester, 'Baca buku');
    await tester.tap(find.text('Catat Refleksi / Status'));
    await tester.pumpAndSettle();
    expect(find.byType(ReflectionBottomSheet), findsOneWidget);
  });

  testWidgets('menu menyebut foto yang sudah ada hari ini', (tester) async {
    screen(tester, 390, 844);
    await pump(tester, [
      testHabit('a', 'Baca buku').copyWith(records: [
        HabitRecord(
          date: '2026-11-26',
          status: 'pending',
          momentImagePath: '/foto/1.jpg',
        ),
      ]),
    ]);
    await openMenu(tester, 'Baca buku');
    expect(find.textContaining('Foto hari ini sudah ada'), findsOneWidget);
  });

  testWidgets('menu rutinitas yang belum pernah dijadwalkan', (tester) async {
    screen(tester, 390, 844);
    // ID = waktu dibuat: baru tadi pagi (Kamis), dijadwalkan setiap Senin.
    final id = '${DateTime(2026, 11, 26, 7).millisecondsSinceEpoch}';
    await pump(tester, [testHabit(id, 'Lari', days: [1])]);
    await openMenu(tester, 'Lari');
    expect(find.text('Tidak ada jadwal 7 hari terakhir'), findsOneWidget);
  });

  for (final (name, width, height) in [
    ('HP kecil', 320.0, 568.0),
    ('HP mendatar', 700.0, 340.0),
  ]) {
    testWidgets('$name: rutinitas pertama terlihat tanpa menggulir',
        (tester) async {
      await tester.runAsync(_loadFonts);
      screen(tester, width, height);
      seedHabits([testHabit('a', 'Mandi'), testHabit('b', 'Baca buku')]);
      await tester.pumpWidget(
        harness(reduceMotion: true, const MainScreen()),
      );
      await tester.pumpAndSettle();
      expect(byKey('habit_checkin_a').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (name, width, height, scale) in [
    ('HP kecil', 320.0, 568.0, 1.6),
    ('HP mendatar', 800.0, 360.0, 1.3),
  ]) {
    testWidgets('$name, huruf besar: Beranda dan menu tidak overflow',
        (tester) async {
      screen(tester, width, height);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, [
        testHabit(
          'a',
          'Minum air putih yang cukup supaya tetap sehat',
          doneAgo: [1, 2, 3],
          target: 8,
          unit: 'gelas besar',
          days: [1, 4, 5],
        ).copyWith(reminderTime: '05:30'),
      ]);
      expect(tester.takeException(), isNull);
      await openMenu(tester, 'Minum air putih yang cukup supaya tetap sehat');
      await tester.ensureVisible(find.text('Hapus Kebiasaan'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Kebiasaan').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
