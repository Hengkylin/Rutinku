import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rutinku_flutter/app.dart';
import 'package:rutinku_flutter/notifiers/profile_notifier.dart';
import 'package:rutinku_flutter/notifiers/theme_mode_notifier.dart';
import 'package:rutinku_flutter/repositories/profile_repository.dart';
import 'package:rutinku_flutter/screens/profile_screen.dart';
import 'package:rutinku_flutter/services/auth_service.dart';
import 'package:rutinku_flutter/theme/app_palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockAuthService extends Mock implements AuthService {}

class _Profile extends ProfileRepository {
  @override
  Future<ProfileData> fetchProfile() async => const ProfileData(name: 'Sari');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('nilai tersimpan dibaca; kosong atau tak dikenal = ikut sistem',
      () async {
    expect(await ThemeModeNotifier.loadSaved(), ThemeMode.system);

    SharedPreferences.setMockInitialValues(
      {ThemeModeNotifier.storageKey: 'dark'},
    );
    expect(await ThemeModeNotifier.loadSaved(), ThemeMode.dark);

    expect(ThemeModeNotifier.parse('ungu'), ThemeMode.system);
  });

  test('pilihan disimpan sehingga bertahan saat aplikasi dibuka lagi',
      () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(themeModeProvider.notifier).select(ThemeMode.dark);

    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(await ThemeModeNotifier.loadSaved(), ThemeMode.dark);
  });

  testWidgets('memilih Gelap lalu Terang di Milikku langsung mengganti warna',
      (tester) async {
    final auth = MockAuthService();
    when(() => auth.onAuthStateChange)
        .thenAnswer((_) => const Stream.empty());
    await tester.pumpWidget(ProviderScope(
      overrides: [profileRepositoryProvider.overrideWithValue(_Profile())],
      child: App(home: const ProfileScreen(), authService: auth),
    ));
    await tester.pumpAndSettle();

    Color background() =>
        AppPalette.of(tester.element(find.text('Milikku'))).background;

    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();
    expect(background(), AppPalette.dark.background);

    await tester.tap(find.text('Terang'));
    await tester.pumpAndSettle();
    expect(background(), AppPalette.light.background);
    expect(tester.takeException(), isNull);
  });
}
