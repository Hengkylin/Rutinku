import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rutinku_flutter/theme/app_palette.dart';
import 'package:rutinku_flutter/models/habit_model.dart';
import 'package:rutinku_flutter/notifiers/habit_notifier.dart';
import 'package:rutinku_flutter/notifiers/profile_notifier.dart';
import 'package:rutinku_flutter/notifiers/today_notifier.dart';
import 'package:rutinku_flutter/repositories/habit_repository.dart';
import 'package:rutinku_flutter/repositories/profile_repository.dart';
import 'package:rutinku_flutter/screens/calendar_screen.dart';
import 'package:rutinku_flutter/screens/dashboard_screen.dart';
import 'package:rutinku_flutter/screens/login_screen.dart';
import 'package:rutinku_flutter/screens/main_screen.dart';
import 'package:rutinku_flutter/services/auth_service.dart';
import 'package:rutinku_flutter/widgets/add_habit_bottom_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockAuthService extends Mock implements AuthService {}

/// Repository yang selalu gagal saat menyimpan check-in.
class FailingCheckInRepository extends HabitRepository {
  @override
  Future<void> toggleCheckIn(String id, DateTime date) async =>
      throw Exception('disk penuh');
}

/// Profil palsu untuk sapaan Dashboard (tanpa Supabase).
class NamedProfileRepository extends ProfileRepository {
  NamedProfileRepository(this.name);

  final String? name;

  @override
  Future<ProfileData> fetchProfile() async => ProfileData(name: name);
}

/// Pertemuan 8 — UX review: layout adaptif, keyboard-safe, aksesibilitas
/// dasar, dan umpan balik aksi.
void main() {
  final now = DateTime(2026, 12, 11, 9); // Jumat 09:00

  void seed(List<HabitModel> habits) {
    SharedPreferences.setMockInitialValues({
      HabitRepository.storageKey:
          json.encode(habits.map((h) => h.toMap()).toList()),
    });
  }

  /// Ukuran layar dalam dp (devicePixelRatio 1).
  void screen(WidgetTester tester, double width, double height,
      {double keyboard = 0}) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, height);
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
  }

  Widget app(
    Widget home, {
    List<Override> overrides = const [],
    double textScale = 1,
  }) =>
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          ...overrides,
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: home,
        ),
      );

  final habits = [
    HabitModel(id: 'a', title: 'Minum air putih, jaga kesehatan'),
    HabitModel(id: 'b', title: 'Baca Buku', reminderTime: '20:00'),
    HabitModel(id: 'c', title: 'Olahraga', targetValue: 3, unit: 'set'),
  ];

  // ===========================================================================
  group('01 Layout adaptif', () {
    testWidgets('HP portrait: NavigationBar di bawah', (tester) async {
      screen(tester, 411, 860);
      seed(habits);
      await tester.pumpWidget(app(const MainScreen()));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.byKey(const Key('main_navigation_bar')), findsOneWidget);
      expect(find.byKey(const Key('main_navigation_rail')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tablet: NavigationRail di samping + dashboard dua panel',
        (tester) async {
      screen(tester, 1280, 800);
      seed(habits);
      await tester.pumpWidget(app(const MainScreen()));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.byKey(const Key('main_navigation_rail')), findsOneWidget);
      expect(find.byKey(const Key('main_navigation_bar')), findsNothing);
      expect(find.byKey(const Key('dashboard_two_pane')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'HP landscape (800x360): dashboard dua panel, daftar & tombol '
        'check-in tetap terlihat, tanpa overflow', (tester) async {
      screen(tester, 800, 360);
      seed(habits);
      await tester.pumpWidget(app(const DashboardScreen()));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('dashboard_two_pane')), findsOneWidget);
      // Tombol check-in rutinitas pertama bisa langsung diketuk.
      await tester.tap(find.byKey(const Key('habit_checkin_a')));
      await tester.pumpAndSettle();
      expect(find.textContaining('" selesai hari ini'), findsOneWidget);
    });

    testWidgets('layar pendek & sempit: seluruh dashboard ikut menggulir',
        (tester) async {
      screen(tester, 400, 500);
      seed(habits);
      await tester.pumpWidget(app(const DashboardScreen()));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('dashboard_compact_scroll')), findsOneWidget);
    });

    testWidgets('huruf sistem besar (1.5x) di HP 360dp: tanpa overflow',
        (tester) async {
      screen(tester, 360, 800);
      seed(habits);
      await tester
          .pumpWidget(app(const DashboardScreen(), textScale: 1.5));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(tester.takeException(), isNull);
    });

    testWidgets('Kalender di HP landscape: dua panel, tanpa overflow',
        (tester) async {
      screen(tester, 800, 360);
      seed(habits);
      await tester.pumpWidget(app(const CalendarScreen()));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('calendar_two_pane')), findsOneWidget);
    });
  });

  // ===========================================================================
  group('02 Keyboard-safe UI', () {
    testWidgets('Login: kolom password tetap terlihat saat keyboard muncul',
        (tester) async {
      screen(tester, 411, 732, keyboard: 320);
      await tester.pumpWidget(MaterialApp(
        home: LoginScreen(authService: MockAuthService()),
      ));
      await tester.pumpAndSettle();

      final password = find.byType(TextFormField).at(1);
      await tester.ensureVisible(password);
      await tester.pumpAndSettle();
      await tester.tap(password);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(tester.getCenter(password).dy, lessThan(732 - 320));
    });

    testWidgets(
        'Tambah rutinitas: kolom nama & tombol Simpan bisa dicapai di atas '
        'keyboard', (tester) async {
      screen(tester, 411, 732, keyboard: 320);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(app(const Scaffold(body: AddHabitBottomSheet())));
      await tester.pumpAndSettle();

      final title = find.byType(TextFormField).first;
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(tester.getCenter(title).dy, lessThan(732 - 320));

      await tester.ensureVisible(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('Simpan')).dy, lessThan(732 - 320));
      expect(tester.takeException(), isNull);
    });
  });

  // ===========================================================================
  group('03 Aksesibilitas dasar', () {
    testWidgets('area sentuh Dashboard >= 48x48 dp (pedoman Android)',
        (tester) async {
      screen(tester, 411, 860);
      seed(habits);
      await tester.pumpWidget(app(const DashboardScreen()));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    });

    testWidgets('tombol ikon punya label untuk pembaca layar (TalkBack)',
        (tester) async {
      final handle = tester.ensureSemantics();
      screen(tester, 411, 860);
      seed(habits);
      await tester.pumpWidget(app(const DashboardScreen()));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.byTooltip('Tambah rutinitas'), findsOneWidget);
      expect(find.byTooltip('Cloud Sync'), findsOneWidget);
      expect(find.byTooltip('Pengingat'), findsOneWidget);
      // Huruf tes lebih lebar dari Roboto, jadi kartu ketiga perlu digulir.
      await tester.drag(
        find.byKey(const Key('dashboard_scroll')),
        const Offset(0, -260),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Edit rutinitas'), findsNWidgets(3));
      expect(find.byTooltip('Abadikan Momen'), findsNWidgets(3));
      expect(
        find.bySemanticsLabel('Tandai "Baca Buku" selesai'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Tambah progres "Olahraga"')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  // ===========================================================================
  group('04 Feedback aksi', () {
    testWidgets('check-in & batal check-in menampilkan SnackBar',
        (tester) async {
      screen(tester, 411, 860);
      seed(habits);
      await tester.pumpWidget(app(const DashboardScreen()));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      await tester.tap(find.byKey(const Key('habit_checkin_b')));
      await tester.pumpAndSettle();
      expect(find.text('"Baca Buku" selesai hari ini'), findsOneWidget);

      // SnackBar check-in hilang sendiri setelah 2 detik.
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      await tester.tap(find.byKey(const Key('habit_checkin_b')));
      await tester.pumpAndSettle();
      expect(find.text('Check-in "Baca Buku" dibatalkan'), findsOneWidget);
    });

    testWidgets('check-in gagal disimpan: SnackBar merah, status kembali',
        (tester) async {
      final handle = tester.ensureSemantics();
      screen(tester, 411, 860);
      seed(habits);
      await tester.pumpWidget(app(
        const DashboardScreen(),
        overrides: [
          habitRepositoryProvider.overrideWithValue(FailingCheckInRepository()),
        ],
      ));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      await tester.tap(find.byKey(const Key('habit_checkin_b')));
      await tester.pumpAndSettle();

      expect(find.text('Gagal menyimpan check-in. Coba lagi.'), findsOneWidget);
      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.backgroundColor, AppPalette.light.dangerFill);
      expect(find.bySemanticsLabel('Tandai "Baca Buku" selesai'),
          findsOneWidget);
      handle.dispose();
    });

    testWidgets('simpan rutinitas baru: sheet tertutup lalu konfirmasi',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(app(Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const AddHabitBottomSheet(),
            ),
            child: const Text('buka'),
          ),
        ),
      )));
      await tester.tap(find.text('buka'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Jalan Pagi');
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.byType(AddHabitBottomSheet), findsNothing);
      expect(
        find.text('Rutinitas "Jalan Pagi" berhasil ditambahkan'),
        findsOneWidget,
      );
    });
  });

  // ===========================================================================
  group('Sapaan Dashboard', () {
    test('sapaan sesuai jam', () {
      String at(int h, [int m = 0]) =>
          greetingFor(DateTime(2026, 12, 11, h, m));
      expect(at(4), 'Selamat pagi');
      expect(at(10, 59), 'Selamat pagi');
      expect(at(11), 'Selamat siang');
      expect(at(15), 'Selamat sore');
      expect(at(18), 'Selamat malam');
      expect(at(3, 59), 'Selamat malam');
    });

    testWidgets('memakai nama profil akun yang login', (tester) async {
      screen(tester, 411, 860);
      seed(habits);
      await tester.pumpWidget(app(
        const DashboardScreen(),
        overrides: [
          profileRepositoryProvider
              .overrideWithValue(NamedProfileRepository('Sinta')),
        ],
      ));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.text('Selamat pagi,'), findsOneWidget); // jam tes 09:00
      expect(find.text('Ayo bertumbuh, Sinta!'), findsOneWidget);
      expect(find.textContaining('Hengky'), findsNothing);
    });

    testWidgets('nama belum diisi / profil gagal dimuat: sapaan tanpa nama',
        (tester) async {
      screen(tester, 411, 860);
      seed(habits);
      await tester.pumpWidget(app(
        const DashboardScreen(),
        overrides: [
          profileRepositoryProvider
              .overrideWithValue(NamedProfileRepository(null)),
        ],
      ));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.text('Ayo bertumbuh hari ini!'), findsOneWidget);
    });
  });
}
