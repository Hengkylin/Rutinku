import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rutinku_flutter/screens/onboarding_screen.dart';
import 'package:rutinku_flutter/services/analytics_service.dart';
import 'package:rutinku_flutter/services/notification_service.dart';
import 'package:rutinku_flutter/utils/date_id.dart';
import 'package:rutinku_flutter/widgets/blocks/block_calendar.dart';
import 'package:rutinku_flutter/widgets/guide_motion.dart';
import 'package:rutinku_flutter/widgets/missed_days_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

class _MockNotifications extends Mock implements NotificationService {}

void main() {
  late _MockNotifications notifications;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    notifications = _MockNotifications();
    when(() => notifications.permissionStatus()).thenAnswer((_) async => false);
    when(() => notifications.requestPermission()).thenAnswer((_) async => true);
  });

  Finder byKey(String key) => find.byKey(Key(key));

  /// Menunggu semua animasi berhenti; gagal kalau ada yang berulang terus.
  Future<void> settle(WidgetTester tester) => tester.pumpAndSettle(
        const Duration(milliseconds: 50),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 6),
      );

  /// Panduan di layar setinggi 1200, karena huruf tes jauh lebih lebar dari
  /// aslinya dan peragaannya harus terlihat tanpa digulir.
  Future<void> pumpGuide(WidgetTester tester, {bool reduceMotion = false}) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1200);
    addTearDown(tester.view.reset);
    return tester.pumpWidget(harness(
      reduceMotion: reduceMotion,
      OnboardingScreen(
        next: (_) => const Scaffold(body: Text('Halaman berikutnya')),
        notificationService: notifications,
      ),
    ));
  }

  Future<void> next(WidgetTester tester) async {
    await tester.tap(byKey('onboarding_next'));
    await settle(tester);
  }

  /// Seberapa terlihat [finder]: hasil kali semua Opacity di atasnya.
  double visibility(WidgetTester tester, Finder finder) => tester
      .widgetList<Opacity>(
        find.ancestor(of: finder, matching: find.byType(Opacity)),
      )
      .fold(1, (value, widget) => value * widget.opacity);

  final ripple = paints
    ..rrect(style: PaintingStyle.stroke, strokeWidth: 3);

  group('Papan balok', () {
    final today = DateId.only(testNow);
    Widget board({bool demo = false}) => harness(Scaffold(
          body: SizedBox(
            width: 360,
            height: 260,
            child: BlockCalendar(
              key: UniqueKey(),
              demo: demo,
              days: [
                for (var i = 27; i >= 0; i--)
                  DaySummary(
                    date: DateId.shift(today, -i),
                    scheduled: 4,
                    done: 3,
                  ),
              ],
              selected: today,
              onSelected: (_) {},
            ),
          ),
        ));

    // Satu tes, karena "sekali sejak aplikasi dibuka" berlaku untuk seluruh
    // berkas tes ini.
    testWidgets('peragaan selalu tumbuh; di Beranda hanya sekali',
        (tester) async {
      // Lebih lama dari pergantian tema kerangka uji (200 ms), lebih singkat
      // dari animasi masuk (950 ms).
      const midway = Duration(milliseconds: 500);
      for (var i = 0; i < 2; i++) {
        await tester.pumpWidget(board(demo: true));
        await tester.pump(midway);
        expect(tester.hasRunningAnimations, isTrue, reason: 'peragaan $i');
        await settle(tester);
      }

      await tester.pumpWidget(board());
      await tester.pump(midway);
      expect(tester.hasRunningAnimations, isTrue,
          reason: 'pertama kali di Beranda, walau panduan sudah dibuka');
      await settle(tester);

      await tester.pumpWidget(board());
      await tester.pump(midway);
      expect(tester.hasRunningAnimations, isFalse, reason: 'berpindah tab');
    });
  });

  group('Isi halaman', () {
    testWidgets('muncul saat halamannya tiba, bukan saat baru mengintip',
        (tester) async {
      await pumpGuide(tester);
      await settle(tester);
      final card = byKey('onboarding_demo_card');

      // Digeser sedikit dari tepi: judulnya terlihat, isinya menunggu.
      final drag = await tester.startGesture(const Offset(300, 700));
      await drag.moveBy(const Offset(-30, 0));
      await drag.moveBy(const Offset(-90, 0));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.textContaining('kartunya membuka menu'), findsOneWidget);
      expect(visibility(tester, card), 0);

      await drag.moveBy(const Offset(-150, 0));
      await drag.up();
      await settle(tester);
      expect(visibility(tester, card), 1);
    });

    testWidgets('tidak diulang saat kembali ke halaman yang sudah dibuka',
        (tester) async {
      await pumpGuide(tester);
      await settle(tester);
      await next(tester);
      await next(tester);
      final conclusion = find.textContaining('Jumat paling sering terlewat');
      expect(visibility(tester, conclusion), 1);

      await tester.tap(byKey('onboarding_back'));
      await settle(tester);
      await tester.tap(byKey('onboarding_next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(visibility(tester, conclusion), 1);
      await settle(tester);
    });

    testWidgets('kesimpulan menunggu grafiknya selesai tumbuh',
        (tester) async {
      await pumpGuide(tester);
      await settle(tester);
      await next(tester);
      await tester.tap(byKey('onboarding_next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 500));
      final growth = tester
          .widget<MissedDaysChart>(byKey('onboarding_demo_chart'))
          .growth;
      expect(growth, inExclusiveRange(0, 1));
      expect(visibility(tester, find.textContaining('Jumat paling')), 0);
      await settle(tester);
      expect(visibility(tester, find.textContaining('Jumat paling')), 1);
    });
  });

  testWidgets('papan bergelombang hanya saat hari ini menjadi penuh',
      (tester) async {
    await pumpGuide(tester);
    await settle(tester);
    // Balok, tombol, dan teksnya diam sebelum 750 ms; gelombangnya 1300 ms.
    Future<bool> movingAfterTap() async {
      await tester.tap(byKey('onboarding_demo_check'));
      for (var ms = 0; ms <= 750; ms += 25) {
        await tester.pump(const Duration(milliseconds: 25));
      }
      final moving = tester.hasRunningAnimations;
      await settle(tester);
      return moving;
    }

    expect(await movingAfterTap(), isTrue, reason: 'ditandai selesai');
    expect(await movingAfterTap(), isFalse, reason: 'dibatalkan');
  });

  group('Petunjuk ketuk', () {
    testWidgets('berdenyut, lalu hilang begitu tombolnya dicoba',
        (tester) async {
      await pumpGuide(tester);
      expect(byKey('onboarding_hint_check'), isNot(ripple));
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pump(const Duration(milliseconds: 900));
      expect(byKey('onboarding_hint_check'), ripple);

      await tester.tap(byKey('onboarding_demo_check'));
      await tester.pump();
      expect(byKey('onboarding_hint_check'), isNot(ripple));
      await settle(tester);
    });

    testWidgets('kartu baru ditunjuk setelah tombolnya dicoba',
        (tester) async {
      await pumpGuide(tester);
      await settle(tester);
      await next(tester);
      expect(byKey('onboarding_hint_card'), isNot(ripple));

      await tester.tap(byKey('onboarding_demo_add'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 950));
      expect(byKey('onboarding_hint_card'), ripple);

      await tester.tap(find.text('Contoh: minum air'));
      await settle(tester);
      expect(find.text('Isi menunya'), findsOneWidget);
      expect(byKey('onboarding_hint_card'), isNot(ripple));
    });
  });

  testWidgets('ketukan cepat di peragaan tidak merusak animasinya',
      (tester) async {
    await pumpGuide(tester);
    for (var i = 0; i < 5; i++) {
      await tester.tap(byKey('onboarding_demo_check'));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await settle(tester);
    expect(find.text('4 dari 4'), findsOneWidget);
    expect(find.text('3 dari 4'), findsNothing);

    await next(tester);
    for (var i = 0; i < 7; i++) {
      await tester.tap(byKey('onboarding_demo_card'));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await settle(tester);
    await tester.tap(byKey('onboarding_demo_add'));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.tap(byKey('onboarding_demo_add'));
    await settle(tester);
    expect(find.text('Isi menunya'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      1,
    );
  });

  testWidgets('"Kembali" bergeser pergi tanpa bisa mundur terlalu jauh',
      (tester) async {
    await pumpGuide(tester);
    await settle(tester);
    await next(tester);
    await tester.tap(byKey('onboarding_back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    // Halamannya sudah berganti, tombolnya masih bergeser keluar.
    expect(byKey('onboarding_back'), findsOneWidget);
    await tester.tap(byKey('onboarding_back'), warnIfMissed: false);
    await settle(tester);
    expect(byKey('onboarding_back'), findsNothing);
    expect(find.text('Satu hari, satu balok'), findsOneWidget);
  });

  testWidgets('pembaca layar hanya mendengar teks yang baru', (tester) async {
    final handle = tester.ensureSemantics();
    var text = '3 dari 4';
    late StateSetter update;
    await tester.pumpWidget(harness(Scaffold(
      body: StatefulBuilder(builder: (context, setState) {
        update = setState;
        return SwapText(text);
      }),
    )));
    update(() => text = '4 dari 4');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.text('3 dari 4'), findsOneWidget); // masih bergeser keluar
    expect(find.bySemanticsLabel('3 dari 4'), findsNothing);
    expect(find.bySemanticsLabel('4 dari 4'), findsOneWidget);
    await settle(tester);
    handle.dispose();
  });

  group('Lonceng', () {
    Future<void> toPreferences(WidgetTester tester) async {
      await pumpGuide(tester);
      await settle(tester);
      for (var i = 0; i < 3; i++) {
        await next(tester);
      }
    }

    testWidgets('berayun saat izin baru diberikan', (tester) async {
      await toPreferences(tester);
      await tester.ensureVisible(byKey('onboarding_permission_button'));
      await tester.tap(byKey('onboarding_permission_button'));
      await tester.pump();
      expect(tester.widget<BellSwing>(find.byType(BellSwing)).play, isTrue);
      await settle(tester);
    });

    testWidgets('diam kalau izinnya sudah ada dari awal', (tester) async {
      when(() => notifications.permissionStatus())
          .thenAnswer((_) async => true);
      await toPreferences(tester);
      expect(tester.widget<BellSwing>(find.byType(BellSwing)).play, isFalse);
    });
  });

  testWidgets('"Kurangi animasi": semua halaman langsung lengkap dan diam',
      (tester) async {
    await pumpGuide(tester, reduceMotion: true);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);

    for (final content in [
      byKey('onboarding_demo_hint'),
      byKey('onboarding_demo_card'),
      find.textContaining('Jumat paling'),
      byKey('onboarding_theme_picker'),
    ]) {
      expect(visibility(tester, content), 1);
      if (content.evaluate().single.widget.key ==
          const Key('onboarding_theme_picker')) {
        break;
      }
      await tester.tap(byKey('onboarding_next'));
      // Dua bingkai: pindah halaman, lalu isinya. Tanpa menunggu waktu.
      await tester.pump();
      await tester.pump();
    }
    await settle(tester);
  });

  testWidgets('grafik hari terlewat: tingginya tetap, angkanya dibacakan utuh',
      (tester) async {
    final handle = tester.ensureSemantics();
    final heights = <double>{};
    for (final growth in [0.0, 0.3, 0.7, 1.0]) {
      await tester.pumpWidget(harness(Scaffold(
        body: Align(
          child: MissedDaysChart(
            missed: const [1, 0, 1, 0, 4, 1, 2],
            growth: growth,
          ),
        ),
      )));
      heights.add(tester.getSize(find.byType(MissedDaysChart)).height);
      expect(find.bySemanticsLabel('Jumat 4 kali terlewat'), findsOneWidget);
    }
    expect(heights, hasLength(1));
    expect(find.text('4'), findsOneWidget);
    handle.dispose();
  });
}
