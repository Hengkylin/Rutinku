import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/models/update_problem.dart';
import 'package:rutinku_flutter/notifiers/profile_notifier.dart';
import 'package:rutinku_flutter/notifiers/update_notifier.dart';
import 'package:rutinku_flutter/repositories/profile_repository.dart';
import 'package:rutinku_flutter/screens/main_screen.dart';
import 'package:rutinku_flutter/screens/profile_screen.dart';
import 'package:rutinku_flutter/services/app_updater.dart';
import 'package:rutinku_flutter/widgets/add_habit_bottom_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';
import 'support/update_fakes.dart';

class _EmptyProfileRepository extends ProfileRepository {
  @override
  Future<ProfileData> fetchProfile() async => const ProfileData();
}

void main() {
  late FakeUpdateRepository repository;
  late FakeAppUpdater updater;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = FakeUpdateRepository(latest: testRelease('1.4.0'));
    updater = FakeAppUpdater();
  });

  List<Override> overrides() => [
        updateRepositoryProvider.overrideWithValue(repository),
        appUpdaterProvider.overrideWithValue(updater),
        profileRepositoryProvider.overrideWithValue(_EmptyProfileRepository()),
      ];

  void screen(WidgetTester tester, double width, double height) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, height);
    addTearDown(tester.view.reset);
  }

  Finder byKey(String key) => find.byKey(Key(key));

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> openMain(WidgetTester tester) async {
    await tester.pumpWidget(
      harness(const MainScreen(), overrides: overrides()),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openFromProfile(WidgetTester tester) async {
    await tester.pumpWidget(
      harness(const ProfileScreen(), overrides: overrides()),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'profile_update_entry');
  }

  group('Saat aplikasi dibuka', () {
    testWidgets('versi, ukuran, dan catatan perubahan ditampilkan',
        (tester) async {
      await openMain(tester);

      expect(find.text('RutinKu 1.4.0 tersedia'), findsOneWidget);
      expect(find.textContaining('versi 1.3.1 (build 16)'), findsOneWidget);
      expect(find.textContaining('61 MB'), findsOneWidget);
      expect(find.text('• Perbaikan sinkron'), findsOneWidget);
    });

    testWidgets('cek update yang lambat tidak menahan aplikasi',
        (tester) async {
      repository.fetchGate = Completer<void>();
      await openMain(tester);
      expect(byKey('main_navigation_bar').evaluate().isNotEmpty ||
          byKey('main_navigation_rail').evaluate().isNotEmpty, isTrue);
      expect(byKey('dashboard_first_habit_button'), findsOneWidget);
      expect(byKey('update_sheet'), findsNothing);

      repository.fetchGate!.complete();
      await tester.pumpAndSettle();
      expect(byKey('update_sheet'), findsOneWidget);
    });

    testWidgets('offline atau sudah terbaru: tidak ada gangguan',
        (tester) async {
      repository.fetchProblem = UpdateProblem.offline;
      await openMain(tester);
      expect(byKey('update_sheet'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(byKey('update_badge'), findsNothing);
    });

    testWidgets('"Nanti" menutup lembar; Milikku tetap diberi tanda',
        (tester) async {
      await openMain(tester);
      await tap(tester, 'update_close');
      expect(byKey('update_sheet'), findsNothing);
      expect(byKey('update_badge'), findsOneWidget);

      // Aplikasi dibuka lagi pada hari yang sama: tidak muncul lagi.
      await tester.pumpWidget(const SizedBox());
      await openMain(tester);
      expect(byKey('update_sheet'), findsNothing);
      expect(byKey('update_badge'), findsOneWidget);
    });

    testWidgets('tidak menutupi form yang sedang diisi', (tester) async {
      repository.fetchGate = Completer<void>();
      await openMain(tester);
      unawaited(AddHabitBottomSheet.show(
        tester.element(byKey('dashboard_first_habit_button')),
      ));
      await tester.pumpAndSettle();

      repository.fetchGate!.complete();
      await tester.pumpAndSettle();
      expect(byKey('update_sheet'), findsNothing);
      expect(find.byType(AddHabitBottomSheet), findsOneWidget);
    });
  });

  group('Dari Milikku', () {
    testWidgets('mengecek sendiri: sudah versi terbaru', (tester) async {
      updater.installed = '1.4.0+17';
      await openFromProfile(tester);
      expect(find.text('RutinKu sudah versi terbaru'), findsOneWidget);
      expect(find.text('Terpasang: versi 1.4.0 (build 17)'), findsOneWidget);

      await tap(tester, 'update_check_again');
      expect(repository.fetches, 2);

      await tap(tester, 'update_close');
      expect(find.text('Versi 1.4.0 terpasang'), findsOneWidget);
    });

    testWidgets('offline: pesan jelas dan tombol coba lagi', (tester) async {
      repository.fetchProblem = UpdateProblem.offline;
      await openFromProfile(tester);
      expect(find.text('Update belum bisa dicek'), findsOneWidget);
      expect(find.text(UpdateProblem.offline.message), findsOneWidget);

      repository.fetchProblem = null;
      await tap(tester, 'update_retry');
      expect(find.text('RutinKu 1.4.0 tersedia'), findsOneWidget);
    });

    testWidgets('progres unduhan terlihat dan bisa dibatalkan',
        (tester) async {
      repository.downloadGate = Completer<void>();
      await openFromProfile(tester);
      await tap(tester, 'update_start');

      final bar =
          tester.widget<LinearProgressIndicator>(byKey('update_progress'));
      expect(bar.value, closeTo(0.5, 0.001));
      expect(find.text('Mengunduh 50%, 31 dari 61 MB'), findsOneWidget);

      await tap(tester, 'update_cancel');
      expect(byKey('update_start'), findsOneWidget);
    });

    testWidgets('unduhan tetap berjalan setelah lembar ditutup',
        (tester) async {
      repository.downloadGate = Completer<void>();
      await openFromProfile(tester);
      await tap(tester, 'update_start');
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(byKey('update_sheet'), findsNothing);
      expect(find.text('Mengunduh 50%'), findsOneWidget);

      repository.downloadGate!.complete();
      await tester.pumpAndSettle();
      expect(updater.dialogs, hasLength(1));
    });

    testWidgets('unduhan gagal lalu diulang sampai dialog Android',
        (tester) async {
      repository.downloadProblem = UpdateProblem.downloadInterrupted;
      await openFromProfile(tester);
      await tap(tester, 'update_start');
      expect(find.text(UpdateProblem.downloadInterrupted.message),
          findsOneWidget);

      repository.downloadProblem = null;
      await tap(tester, 'update_retry');
      expect(byKey('update_installing'), findsOneWidget);

      updater.dialogs.single.complete(InstallResult.cancelled);
      await tester.pumpAndSettle();
      expect(find.text(UpdateProblem.installCancelled.message), findsOneWidget);
      expect(find.text('Pasang'), findsOneWidget);
    });

    testWidgets('izin ditolak: dijelaskan dan bisa dibuka lagi',
        (tester) async {
      updater
        ..allowed = false
        ..grants = false;
      await openFromProfile(tester);
      await tap(tester, 'update_start');
      expect(byKey('update_permission_info'), findsOneWidget);

      await tap(tester, 'update_grant');
      expect(find.text(UpdateProblem.permissionDenied.message), findsOneWidget);

      updater.grants = true;
      await tap(tester, 'update_retry');
      expect(byKey('update_installing'), findsOneWidget);
    });

    testWidgets('tanda tangan berbeda: tanpa tombol coba lagi', (tester) async {
      updater.verifyProblem = UpdateProblem.signatureMismatch;
      await openFromProfile(tester);
      await tap(tester, 'update_start');
      expect(find.text(UpdateProblem.signatureMismatch.message),
          findsOneWidget);
      expect(byKey('update_retry'), findsNothing);
      expect(byKey('update_close'), findsOneWidget);
    });
  });

  group('Muat di layar', () {
    for (final (name, width, height) in [
      ('HP kecil', 320.0, 568.0),
      ('HP mendatar', 800.0, 360.0),
    ]) {
      testWidgets('$name, huruf besar, catatan panjang', (tester) async {
        screen(tester, width, height);
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        repository.latest = testRelease(
          '1.4.0',
          notes: List.generate(40, (i) => '• Perubahan nomor $i').join('\n'),
        );
        await openFromProfile(tester);
        expect(tester.takeException(), isNull);

        repository.downloadGate = Completer<void>();
        await tap(tester, 'update_start');
        expect(byKey('update_progress'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
