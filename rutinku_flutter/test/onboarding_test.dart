import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rutinku_flutter/app.dart';
import 'package:rutinku_flutter/notifiers/default_reminder_notifier.dart';
import 'package:rutinku_flutter/notifiers/profile_notifier.dart';
import 'package:rutinku_flutter/notifiers/theme_mode_notifier.dart';
import 'package:rutinku_flutter/repositories/profile_repository.dart';
import 'package:rutinku_flutter/screens/login_screen.dart';
import 'package:rutinku_flutter/screens/main_screen.dart';
import 'package:rutinku_flutter/screens/onboarding_screen.dart';
import 'package:rutinku_flutter/screens/profile_screen.dart';
import 'package:rutinku_flutter/screens/reminder_screen.dart';
import 'package:rutinku_flutter/services/auth_service.dart';
import 'package:rutinku_flutter/services/notification_service.dart';
import 'package:rutinku_flutter/services/onboarding_store.dart';
import 'package:rutinku_flutter/widgets/add_habit_bottom_sheet.dart';
import 'package:rutinku_flutter/widgets/blocks/block_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

import 'support/app_harness.dart';

class _MockAuthService extends Mock implements AuthService {}

class _MockNotifications extends Mock implements NotificationService {}

class _Profile extends ProfileRepository {
  @override
  Future<ProfileData> fetchProfile() async => const ProfileData(name: 'Sari');
}

void main() {
  late _MockNotifications notifications;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    notifications = _MockNotifications();
    when(() => notifications.permissionStatus()).thenAnswer((_) async => false);
    when(() => notifications.requestPermission())
        .thenAnswer((_) async => true);
  });

  Finder byKey(String key) => find.byKey(Key(key));

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> toLastPage(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tap(tester, 'onboarding_next');
    }
  }

  /// Panduan saat aplikasi pertama dibuka; halaman berikutnya tiruan.
  Future<void> pumpFirstRun(WidgetTester tester) async {
    await tester.pumpWidget(harness(
      OnboardingScreen(
        next: (_) => const Scaffold(body: Text('Halaman berikutnya')),
        notificationService: notifications,
      ),
    ));
    await tester.pumpAndSettle();
  }

  group('Kapan panduan muncul', () {
    Future<void> pumpApp(
      WidgetTester tester, {
      required bool pending,
      bool loggedIn = false,
    }) async {
      final auth = _MockAuthService();
      when(() => auth.onAuthStateChange)
          .thenAnswer((_) => const Stream.empty());
      when(() => auth.currentUser).thenReturn(
        loggedIn
            ? const User(
                id: 'user-1',
                appMetadata: {},
                userMetadata: {},
                aud: 'authenticated',
                createdAt: '2026-12-01T00:00:00Z',
              )
            : null,
      );
      await tester.pumpWidget(ProviderScope(
        overrides: [
          onboardingPendingProvider.overrideWithValue(pending),
          profileRepositoryProvider.overrideWithValue(_Profile()),
        ],
        child: App(authService: auth),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('pertama dibuka: panduan dulu, lalu Login', (tester) async {
      await pumpApp(tester, pending: true);
      expect(find.byType(OnboardingScreen), findsOneWidget);

      await toLastPage(tester);
      await tap(tester, 'onboarding_next');
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(await OnboardingStore.isDone(), isTrue);
    });

    testWidgets('sudah login (baru update): panduan dulu, lalu Beranda',
        (tester) async {
      await pumpApp(tester, pending: true, loggedIn: true);
      expect(find.byType(OnboardingScreen), findsOneWidget);

      await tap(tester, 'onboarding_skip');
      expect(find.byType(MainScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });

    testWidgets('sudah pernah selesai: langsung ke tujuan', (tester) async {
      await pumpApp(tester, pending: false);
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    test('catatan panduan bertahan setelah aplikasi ditutup', () async {
      expect(await OnboardingStore.isDone(), isFalse);
      await OnboardingStore.markDone();
      expect(await OnboardingStore.isDone(), isTrue);
    });
  });

  group('Berpindah halaman', () {
    testWidgets('Lanjut, Kembali, dan tombol kembali Android', (tester) async {
      await pumpFirstRun(tester);
      expect(find.text('Satu hari, satu balok'), findsOneWidget);
      expect(byKey('onboarding_back'), findsNothing);

      await tap(tester, 'onboarding_next');
      expect(find.textContaining('kartunya membuka menu'), findsOneWidget);
      await tap(tester, 'onboarding_next');
      expect(find.text('Lihat polanya'), findsOneWidget);
      await tap(tester, 'onboarding_back');
      expect(find.textContaining('kartunya membuka menu'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Satu hari, satu balok'), findsOneWidget);
      expect(await OnboardingStore.isDone(), isFalse);
    });

    testWidgets('langkah dibacakan pembaca layar', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpFirstRun(tester);
      expect(find.bySemanticsLabel('Langkah 1 dari 4'), findsOneWidget);
      await tap(tester, 'onboarding_next');
      expect(find.bySemanticsLabel('Langkah 2 dari 4'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('halaman terakhir: "Lewati" hilang dan tidak bisa ditekan',
        (tester) async {
      await pumpFirstRun(tester);
      await toLastPage(tester);
      expect(find.text('Mulai mencatat'), findsOneWidget);
      expect(byKey('onboarding_skip').hitTestable(), findsNothing);
    });

    testWidgets('ketukan ganda pada Lanjut tidak melewati preferensi',
        (tester) async {
      await pumpFirstRun(tester);
      await tap(tester, 'onboarding_next');
      await tap(tester, 'onboarding_next');
      await tester.tap(byKey('onboarding_next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(byKey('onboarding_next'));
      await tester.pumpAndSettle();
      expect(find.text('Atur sesuai kebiasaanmu'), findsOneWidget);
      expect(await OnboardingStore.isDone(), isFalse);
    });

    testWidgets('ketukan ganda pada Mulai hanya berpindah sekali',
        (tester) async {
      await pumpFirstRun(tester);
      await toLastPage(tester);
      await tester.tap(byKey('onboarding_next'));
      await tester.tap(byKey('onboarding_next'));
      await tester.pumpAndSettle();
      expect(find.text('Halaman berikutnya'), findsOneWidget);
      verify(() => notifications.requestPermission()).called(1);
    });
  });

  testWidgets('peragaan: check-in menaikkan balok hari ini, bisa dibatalkan',
      (tester) async {
    await pumpFirstRun(tester);
    DaySummaryView today() {
      final day =
          tester.widget<BlockCalendar>(find.byType(BlockCalendar)).days.last;
      return (day.done, day.scheduled);
    }

    expect(today(), (3, 4));
    await tap(tester, 'onboarding_demo_check');
    expect(today(), (4, 4));
    expect(find.text('4 dari 4'), findsOneWidget);
    expect(find.textContaining('semua rutinitas selesai'), findsOneWidget);

    await tap(tester, 'onboarding_demo_check');
    expect(today(), (3, 4));
    // Contoh tidak pernah masuk ke data pengguna.
    expect(await storedHabits(), isEmpty);
  });

  testWidgets('peragaan kartu: [+] sampai target, koreksi, lalu isi menunya',
      (tester) async {
    await pumpFirstRun(tester);
    await tap(tester, 'onboarding_next');
    expect(find.text('6 dari 8 gelas'), findsOneWidget);
    expect(find.text('Isi menunya'), findsNothing);

    await tap(tester, 'onboarding_demo_add');
    await tester.longPress(byKey('onboarding_demo_add'));
    await tester.pumpAndSettle();
    expect(find.text('6 dari 8 gelas'), findsOneWidget);

    await tap(tester, 'onboarding_demo_add');
    await tap(tester, 'onboarding_demo_add');
    expect(find.text('8 dari 8 gelas'), findsOneWidget);
    expect(find.textContaining('Target tercapai'), findsOneWidget);
    await tap(tester, 'onboarding_demo_add'); // centang: kurangi satu
    expect(find.text('7 dari 8 gelas'), findsOneWidget);

    await tester.tap(find.text('Contoh: minum air'));
    await tester.pumpAndSettle();
    expect(find.text('Isi menunya'), findsOneWidget);
    expect(find.text('Abadikan momen'), findsOneWidget);
    expect(await storedHabits(), isEmpty);
  });

  group('Izin notifikasi', () {
    testWidgets('diminta dari panduan, tidak diulang saat selesai',
        (tester) async {
      await pumpFirstRun(tester);
      await toLastPage(tester);
      await tap(tester, 'onboarding_permission_button');
      expect(byKey('onboarding_permission_granted'), findsOneWidget);

      await tap(tester, 'onboarding_next');
      verify(() => notifications.requestPermission()).called(1);
    });

    testWidgets('ditolak: dijelaskan, tetap bisa lanjut', (tester) async {
      when(() => notifications.requestPermission())
          .thenAnswer((_) async => false);
      await pumpFirstRun(tester);
      await toLastPage(tester);
      await tap(tester, 'onboarding_permission_button');
      expect(byKey('onboarding_permission_denied'), findsOneWidget);

      await tap(tester, 'onboarding_next');
      expect(find.text('Halaman berikutnya'), findsOneWidget);
    });

    testWidgets('dinyalakan di Pengaturan HP: status ikut diperbarui',
        (tester) async {
      when(() => notifications.requestPermission())
          .thenAnswer((_) async => false);
      await pumpFirstRun(tester);
      await toLastPage(tester);
      await tap(tester, 'onboarding_permission_button');
      expect(byKey('onboarding_permission_denied'), findsOneWidget);

      when(() => notifications.permissionStatus())
          .thenAnswer((_) async => true);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(byKey('onboarding_permission_granted'), findsOneWidget);
      expect(byKey('onboarding_permission_denied'), findsNothing);
    });

    testWidgets('sudah diizinkan sebelumnya: tidak ditanya lagi',
        (tester) async {
      when(() => notifications.permissionStatus())
          .thenAnswer((_) async => true);
      await pumpFirstRun(tester);
      await toLastPage(tester);
      expect(byKey('onboarding_permission_granted'), findsOneWidget);
      expect(byKey('onboarding_permission_button'), findsNothing);
    });

    testWidgets('panduan dilewati: izin tetap diminta sekali', (tester) async {
      await pumpFirstRun(tester);
      await tap(tester, 'onboarding_skip');
      expect(find.text('Halaman berikutnya'), findsOneWidget);
      verify(() => notifications.requestPermission()).called(1);
      expect(await OnboardingStore.isDone(), isTrue);
    });
  });

  group('Preferensi awal', () {
    testWidgets('tema langsung berlaku dan tersimpan', (tester) async {
      await pumpFirstRun(tester);
      await toLastPage(tester);
      await tester.tap(find.text('Gelap'));
      await tester.pumpAndSettle();
      expect(await ThemeModeNotifier.loadSaved(), ThemeMode.dark);
    });

    testWidgets('jam pengingat bawaan mengisi form tambah rutinitas',
        (tester) async {
      await pumpFirstRun(tester);
      await toLastPage(tester);
      await tap(tester, 'default_reminder_19:00');
      expect(await DefaultReminderNotifier.loadSaved(), '19:00');

      unawaited(AddHabitBottomSheet.show(
        tester.element(byKey('onboarding_screen')),
      ));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(byKey('reminder_time_field'))
            .controller!
            .text,
        '19:00',
      );
    });

    testWidgets('jam lain dipilih lewat pemilih jam, lalu bisa dikosongkan',
        (tester) async {
      await pumpFirstRun(tester);
      await toLastPage(tester);
      await tap(tester, 'default_reminder_other');
      expect(find.text('Pilih jam pengingat'), findsOneWidget);
      final ok = MaterialLocalizations.of(
        tester.element(find.text('Pilih jam pengingat')),
      ).okButtonLabel;
      await tester.tap(find.text(ok));
      await tester.pumpAndSettle();
      expect(find.text('Pukul 06:00'), findsOneWidget);
      expect(await DefaultReminderNotifier.loadSaved(), '06:00');

      await tap(tester, 'default_reminder_none');
      expect(find.text('Jam lain'), findsOneWidget);
      expect(await DefaultReminderNotifier.loadSaved(), isNull);
    });

    test('jam tersimpan yang rusak dianggap tidak ada', () async {
      for (final value in ['25:00', '7:5', 'pagi', '', '07:00:00']) {
        SharedPreferences.setMockInitialValues(
          {DefaultReminderNotifier.storageKey: value},
        );
        expect(await DefaultReminderNotifier.loadSaved(), isNull,
            reason: value);
      }
    });

    testWidgets('bisa diganti lagi dari halaman Pengingat', (tester) async {
      await tester.pumpWidget(harness(
        ReminderScreen(notificationService: notifications),
      ));
      await tester.pumpAndSettle();
      await tap(tester, 'default_reminder_07:00');
      expect(await DefaultReminderNotifier.loadSaved(), '07:00');
    });
  });

  testWidgets('dibuka lagi dari Milikku: kembali tanpa meminta izin',
      (tester) async {
    SharedPreferences.setMockInitialValues({OnboardingStore.doneKey: true});
    await tester.pumpWidget(harness(
      const ProfileScreen(),
      overrides: [profileRepositoryProvider.overrideWithValue(_Profile())],
    ));
    await tester.pumpAndSettle();
    await tap(tester, 'profile_guide_entry');
    expect(find.byType(OnboardingScreen), findsOneWidget);

    await toLastPage(tester);
    expect(find.text('Selesai'), findsOneWidget);
    await tap(tester, 'onboarding_next');
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.text('Milikku'), findsOneWidget);
    verifyNever(() => notifications.requestPermission());
  });

  group('Muat di layar', () {
    for (final (name, width, height, scale) in [
      ('HP kecil', 320.0, 568.0, 1.0),
      ('HP kecil, huruf besar', 320.0, 568.0, 2.0),
      ('HP mendatar', 800.0, 360.0, 1.0),
      ('tablet', 1280.0, 800.0, 1.0),
    ]) {
      testWidgets(name, (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, height);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpFirstRun(tester);
        for (var i = 0; i < 4; i++) {
          expect(tester.takeException(), isNull, reason: 'halaman ${i + 1}');
          await tap(tester, 'onboarding_next');
        }
        expect(find.text('Halaman berikutnya'), findsOneWidget);
      });
    }
  });
}

typedef DaySummaryView = (int done, int scheduled);
