import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/notifiers/assistant_notifier.dart';
import 'package:rutinku_flutter/notifiers/habit_notifier.dart';
import 'package:rutinku_flutter/screens/assistant_screen.dart';
import 'package:rutinku_flutter/services/assistant_service.dart';
import 'package:rutinku_flutter/widgets/month_grid.dart' show ShareBar;

import 'support/app_harness.dart';

void main() {
  // "Jurnal" selalu gagal setiap Selasa (2, 9, 16, 23 hari lalu).
  final jurnal = testHabit(
    '1',
    'Jurnal',
    doneAgo: [for (var i = 0; i <= 28; i++) if (i % 7 != 2) i],
  );

  Future<ProviderContainer> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      harness(reduceMotion: true, const Scaffold(body: AssistantScreen())),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(AssistantScreen)),
    );
  }

  testWidgets('pertanyaan awal, jawaban, lalu pertanyaan lanjutan',
      (tester) async {
    seedHabits([jurnal]);
    await pump(tester);
    expect(find.byKey(const Key('assistant_starters')), findsOneWidget);

    await tester.tap(find.text(AssistantService.askWeek));
    await tester.pumpAndSettle();
    expect(find.textContaining('jadwal selesai, atau'), findsOneWidget);
    expect(find.byKey(const Key('assistant_starters')), findsNothing);

    await tester.tap(find.descendant(
      of: find.byKey(const Key('assistant_follow_ups')),
      matching: find.text(AssistantService.askSuggestions),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('assistant_proposal_1')), findsOneWidget);
  });

  testWidgets('batang rangkuman rata kiri dan sama lebar agar bisa dibandingkan',
      (tester) async {
    seedHabits([
      jurnal,
      testHabit('2', 'Lari', doneAgo: [1, 3, 8, 10, 20, 27]),
    ]);
    await pump(tester);
    await tester.tap(find.text(AssistantService.askWeek));
    await tester.pumpAndSettle();

    final bars = find.byType(ShareBar);
    expect(bars, findsNWidgets(2));
    final first = tester.getRect(bars.first);
    final second = tester.getRect(bars.last);
    expect(second.left, first.left);
    expect(second.width, first.width);
    // Angkanya menempel ke tepi kanan batang.
    final value = tester.getRect(find.textContaining(RegExp(r'^\d+ dari 7$')).first);
    expect(value.right, closeTo(first.right, 1));
  });

  testWidgets('pertanyaan yang diketik dijawab dan kolomnya dikosongkan',
      (tester) async {
    seedHabits([jurnal]);
    await pump(tester);
    await tester.enterText(
        find.byKey(const Key('assistant_input')), 'gimana jurnal?');
    await tester.tap(find.byKey(const Key('assistant_send')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Jurnal selesai 24 dari 28 kali'), findsOneWidget);
    expect(find.text('gimana jurnal?'), findsOneWidget); // gelembung saja
  });

  testWidgets('usulan membuka form Edit dan baru tersimpan setelah Simpan',
      (tester) async {
    seedHabits([jurnal]);
    final container = await pump(tester);
    container.read(assistantProvider.notifier)
        .ask(AssistantService.askSuggestions);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('assistant_proposal_1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Usulan: Liburkan setiap Selasa'), findsOneWidget);
    expect((await storedHabits()).single.scheduledDays, isEmpty);

    final save = find.text('Simpan perubahan');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect((await storedHabits()).single.scheduledDays, [1, 3, 4, 5, 6, 7]);
  });

  testWidgets('usulan untuk rutinitas yang sudah dihapus tidak membuka form',
      (tester) async {
    seedHabits([jurnal]);
    final container = await pump(tester);
    container.read(assistantProvider.notifier)
        .ask(AssistantService.askSuggestions);
    await tester.pumpAndSettle();
    await container.read(habitNotifierProvider.notifier).deleteHabit('1');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('assistant_proposal_1')));
    await tester.pump();
    expect(find.text('"Jurnal" sudah dihapus'), findsOneWidget);
  });

  testWidgets('percakapan bisa dihapus dan kembali ke pertanyaan awal',
      (tester) async {
    seedHabits([jurnal]);
    final container = await pump(tester);
    container.read(assistantProvider.notifier).ask('halo');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('assistant_clear')));
    await tester.tap(find.byKey(const Key('assistant_clear')));
    await tester.pumpAndSettle();
    expect(container.read(assistantProvider), isEmpty);
    expect(find.byKey(const Key('assistant_starters')), findsOneWidget);
  });

  testWidgets('belum ada rutinitas: diarahkan membuat satu', (tester) async {
    seedHabits([]);
    await pump(tester);
    expect(find.textContaining('tab Tugas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
