import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/models/habit_model.dart';
import 'package:rutinku_flutter/notifiers/habit_notifier.dart';
import 'package:rutinku_flutter/notifiers/profile_notifier.dart';
import 'package:rutinku_flutter/repositories/habit_repository.dart';
import 'package:rutinku_flutter/repositories/profile_repository.dart';
import 'package:rutinku_flutter/screens/dashboard_screen.dart';
import 'package:rutinku_flutter/screens/profile_screen.dart';
import 'package:rutinku_flutter/widgets/add_habit_bottom_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'profile_form_test.dart' show FakeProfileRepository;

/// HabitRepository palsu: bisa gagal saat memuat dan menahan proses simpan.
class FakeHabitRepository extends HabitRepository {
  FakeHabitRepository({this.habits = const [], this.failLoad = false});

  List<HabitModel> habits;
  bool failLoad;
  Completer<void>? loadGate;
  Completer<void>? addGate;
  int addCalls = 0;

  @override
  Future<List<HabitModel>> fetchHabits({bool forceError = false}) async {
    await loadGate?.future;
    if (failLoad) throw Exception('Gagal memuat rutinitas');
    return habits;
  }

  @override
  Future<void> addHabit(
    String title, {
    String? category,
    String? reminderTime,
    String? parentHabitId,
    int targetValue = 1,
    String? unit,
    List<int>? scheduledDays,
  }) async {
    addCalls++;
    await addGate?.future;
    habits = [...habits, HabitModel(id: 'baru', title: title)];
  }
}

/// Pertemuan 4: enam kondisi UI untuk dua fitur berbasis Riverpod.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Retry otomatis Riverpod dimatikan agar error state stabil di tes.
  Widget app(List<Override> overrides, Widget home) => ProviderScope(
        overrides: overrides,
        retry: (retryCount, error) => null,
        child: MaterialApp(home: home),
      );

  // ===========================================================================
  // Fitur 1 — Manajemen Kebiasaan (HabitNotifier → HabitRepository)
  // ===========================================================================
  group('Fitur 1: Manajemen Kebiasaan', () {
    Widget dashboard(FakeHabitRepository repo) => app(
          [habitRepositoryProvider.overrideWithValue(repo)],
          const DashboardScreen(),
        );

    testWidgets('1. initial loading', (tester) async {
      final repo = FakeHabitRepository()..loadGate = Completer<void>();
      await tester.pumpWidget(dashboard(repo));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsWidgets);
      repo.loadGate!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('2. data berhasil dimuat', (tester) async {
      final repo = FakeHabitRepository(
        habits: [HabitModel(id: 'h1', title: 'Minum Air')],
      );
      await tester.pumpWidget(dashboard(repo));
      await tester.pumpAndSettle();

      expect(find.text('Minum Air'), findsOneWidget);
    });

    testWidgets('3. empty state', (tester) async {
      await tester.pumpWidget(dashboard(FakeHabitRepository()));
      await tester.pumpAndSettle();

      expect(
        find.text('Belum ada rutinitas.\nYuk, buat kebiasaan pertamamu!'),
        findsOneWidget,
      );
    });

    testWidgets('4. error state + tombol Coba Lagi memuat ulang',
        (tester) async {
      final repo = FakeHabitRepository(
        habits: [HabitModel(id: 'h1', title: 'Minum Air')],
        failLoad: true,
      );
      await tester.pumpWidget(dashboard(repo));
      await tester.pumpAndSettle();

      expect(find.textContaining('Gagal memuat rutinitas'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      repo.failLoad = false;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Minum Air'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsNothing);
    });

    testWidgets('5. validasi input form tambah', (tester) async {
      final repo = FakeHabitRepository();
      await tester.pumpWidget(app(
        [habitRepositoryProvider.overrideWithValue(repo)],
        const Scaffold(body: AddHabitBottomSheet()),
      ));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'ab');
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pump();

      expect(find.text('Minimal 3 karakter'), findsOneWidget);
      expect(repo.addCalls, 0);
    });

    testWidgets('6. loading submit: tombol nonaktif, tidak bisa double tap',
        (tester) async {
      final repo = FakeHabitRepository()..addGate = Completer<void>();
      await tester.pumpWidget(app(
        [habitRepositoryProvider.overrideWithValue(repo)],
        const Scaffold(body: AddHabitBottomSheet()),
      ));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Minum Air');
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pump();

      final submitButton = find.ancestor(
        of: find.byType(CircularProgressIndicator),
        matching: find.byType(ElevatedButton),
      );
      expect(submitButton, findsOneWidget);
      expect(tester.widget<ElevatedButton>(submitButton).onPressed, isNull);

      await tester.tap(submitButton, warnIfMissed: false);
      await tester.pump();
      expect(repo.addCalls, 1, reason: 'tap kedua diabaikan');

      repo.addGate!.complete();
      await tester.pumpAndSettle();
      expect(repo.habits.single.title, 'Minum Air');
    });
  });

  // ===========================================================================
  // Fitur 2 — Profil (ProfileNotifier → ProfileRepository → tabel `users`)
  // ===========================================================================
  group('Fitur 2: Profil', () {
    Widget profile(FakeProfileRepository repo) => app(
          [profileRepositoryProvider.overrideWithValue(repo)],
          const ProfileScreen(),
        );

    testWidgets('1. initial loading', (tester) async {
      final repo = FakeProfileRepository()..loadGate = Completer<void>();
      await tester.pumpWidget(profile(repo));
      await tester.pump();

      expect(find.byKey(const Key('profile_loading')), findsOneWidget);
      repo.loadGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile_loading')), findsNothing);
    });

    testWidgets('2. data berhasil dimuat ke form', (tester) async {
      final repo = FakeProfileRepository(
        profile: const ProfileData(name: 'Hengky', phone: '081234567890'),
      );
      await tester.pumpWidget(profile(repo));
      await tester.pumpAndSettle();

      expect(find.text('Hengky'), findsOneWidget);
      expect(find.text('081234567890'), findsOneWidget);
      expect(find.byKey(const Key('profile_empty_state')), findsNothing);
    });

    testWidgets('3. empty state: profil belum diisi', (tester) async {
      await tester.pumpWidget(profile(FakeProfileRepository()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('profile_empty_state')), findsOneWidget);
      expect(find.byKey(const Key('profile_save_button')), findsOneWidget);
    });

    testWidgets('4. error state + Coba Lagi memuat ulang', (tester) async {
      final repo = FakeProfileRepository(
        profile: const ProfileData(name: 'Hengky'),
        loadError: Exception(ProfileRepository.loadErrorMessage),
      );
      await tester.pumpWidget(profile(repo));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('profile_error_state')), findsOneWidget);
      expect(find.text(ProfileRepository.loadErrorMessage), findsOneWidget);

      repo.loadError = null;
      await tester.tap(find.byKey(const Key('profile_retry_button')));
      await tester.pumpAndSettle();

      expect(repo.loadCalls, 2);
      expect(find.byKey(const Key('profile_error_state')), findsNothing);
      expect(find.text('Hengky'), findsOneWidget);
    });

    testWidgets('5. validasi input form', (tester) async {
      final repo = FakeProfileRepository();
      await tester.pumpWidget(profile(repo));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('profile_name_field')), 'Hi');
      await tester.tap(find.byKey(const Key('profile_save_button')));
      await tester.pump();

      expect(find.text('Nama minimal 3 karakter'), findsOneWidget);
      expect(repo.calls, 0);
    });

    testWidgets('6. loading submit: tidak bisa double tap, empty state hilang',
        (tester) async {
      final repo = FakeProfileRepository();
      await tester.pumpWidget(profile(repo));
      await tester.pumpAndSettle();

      await tester.enterText(
          find.byKey(const Key('profile_name_field')), 'Hengky');
      await tester.tap(find.byKey(const Key('profile_save_button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('profile_save_button')),
          warnIfMissed: false);
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(repo.calls, 1, reason: 'tap kedua diabaikan');

      await tester.pumpAndSettle();
      expect(find.text('Profil berhasil diperbarui!'), findsOneWidget);
      expect(find.byKey(const Key('profile_empty_state')), findsNothing);
    });
  });
}
