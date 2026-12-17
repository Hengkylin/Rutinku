import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rutinku_flutter/notifiers/today_notifier.dart';
import 'package:rutinku_flutter/screens/login_screen.dart';
import 'package:rutinku_flutter/screens/main_screen.dart';
import 'package:rutinku_flutter/services/auth_service.dart';
import 'package:rutinku_flutter/services/session_policy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockAuthService extends Mock implements AuthService {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

final _user = User(
  id: 'user-1',
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: '2026-12-01T00:00:00Z',
);

/// Batas umur sesi (token): logout otomatis setelah [SessionPolicy.maxAge].
void main() {
  final loginAt = DateTime(2026, 12, 10, 8); // Kamis 08:00

  group('SessionPolicy', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('berlaku 7 hari sejak login', () {
      expect(SessionPolicy.maxAge, const Duration(days: 7));
      expect(SessionPolicy.expiresAt(loginAt), DateTime(2026, 12, 17, 8));
      expect(SessionPolicy.describeMaxAge(), '7 hari');
    });

    test('belum kedaluwarsa sebelum 7 hari, kedaluwarsa tepat 7 hari', () {
      expect(
        SessionPolicy.isExpired(loginAt, DateTime(2026, 12, 17, 7, 59)),
        isFalse,
      );
      expect(SessionPolicy.isExpired(loginAt, DateTime(2026, 12, 17, 8)),
          isTrue);
      expect(SessionPolicy.isExpired(loginAt, DateTime(2026, 12, 20)), isTrue);
    });

    test('awal sesi dicatat lalu dihapus saat logout', () async {
      expect(await SessionPolicy.startedAt(), isNull);
      await SessionPolicy.markStarted(loginAt);
      expect(await SessionPolicy.startedAt(), loginAt);
      await SessionPolicy.clear();
      expect(await SessionPolicy.startedAt(), isNull);
    });
  });

  group('AuthService mencatat & membersihkan sesi', () {
    late MockGoTrueClient client;
    late AuthService service;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      client = MockGoTrueClient();
      service = AuthService(client: client);
    });

    test('login berhasil → awal sesi tercatat', () async {
      when(() => client.signInWithPassword(
            email: any(named: 'email'),
            password: any(named: 'password'),
          )).thenAnswer((_) async => AuthResponse(
            session: Session(
              accessToken: 'token',
              tokenType: 'bearer',
              user: _user,
            ),
          ));

      await service.login('user@mail.com', 'rahasia');

      expect(await SessionPolicy.startedAt(), isNotNull);
    });

    test('logout → catatan sesi dihapus', () async {
      await SessionPolicy.markStarted(loginAt);
      when(() => client.signOut()).thenAnswer((_) async {});

      await service.logout();

      expect(await SessionPolicy.startedAt(), isNull);
    });
  });

  group('MainScreen: logout otomatis', () {
    late MockAuthService auth;
    late DateTime now;

    setUp(() {
      auth = MockAuthService();
      when(() => auth.currentUser).thenReturn(_user);
      when(() => auth.logout()).thenAnswer((_) async {});
    });

    Future<void> pump(WidgetTester tester, {DateTime? startedAt}) async {
      SharedPreferences.setMockInitialValues({
        if (startedAt != null)
          SessionPolicy.startedAtKey: startedAt.toIso8601String(),
      });
      await tester.pumpWidget(ProviderScope(
        overrides: [clockProvider.overrideWithValue(() => now)],
        child: MaterialApp(home: MainScreen(authService: auth)),
      ));
      await tester.pumpAndSettle(const Duration(seconds: 3));
    }

    testWidgets('sesi > 7 hari: logout, kembali ke Login + pesan',
        (tester) async {
      now = DateTime(2026, 12, 17, 9); // 7 hari 1 jam setelah login
      await pump(tester, startedAt: loginAt);

      verify(() => auth.logout()).called(1);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(MainScreen), findsNothing);
      expect(find.text(SessionPolicy.expiredMessage), findsOneWidget);
    });

    testWidgets('sesi masih berlaku: tetap di aplikasi', (tester) async {
      now = DateTime(2026, 12, 12, 9); // 2 hari setelah login
      await pump(tester, startedAt: loginAt);

      verifyNever(() => auth.logout());
      expect(find.byType(MainScreen), findsOneWidget);
      expect(await SessionPolicy.startedAt(), loginAt);
    });

    testWidgets('kedaluwarsa saat aplikasi di latar belakang → dicek saat '
        'aplikasi dibuka lagi', (tester) async {
      now = DateTime(2026, 12, 16, 9);
      await pump(tester, startedAt: loginAt);
      expect(find.byType(MainScreen), findsOneWidget);

      // HP ditinggal semalam; aplikasi dibuka lagi setelah batas 7 hari.
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      now = DateTime(2026, 12, 17, 10);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle(const Duration(seconds: 3));

      verify(() => auth.logout()).called(1);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('sesi lama tanpa catatan: mulai dihitung sekarang',
        (tester) async {
      now = DateTime(2026, 12, 12, 9);
      await pump(tester);

      verifyNever(() => auth.logout());
      expect(await SessionPolicy.startedAt(), now);
    });
  });
}
