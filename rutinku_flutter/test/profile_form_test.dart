import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/theme/app_palette.dart';
import 'package:rutinku_flutter/notifiers/profile_notifier.dart';
import 'package:rutinku_flutter/repositories/profile_repository.dart';
import 'package:rutinku_flutter/services/auth_service.dart';
import 'package:rutinku_flutter/widgets/profile_form.dart';

/// Repository palsu agar pengujian tidak menembak Supabase sungguhan.
/// Dipakai juga oleh state_management_test.dart.
class FakeProfileRepository extends ProfileRepository {
  FakeProfileRepository({
    this.error,
    this.profile = const ProfileData(),
    this.loadError,
  });

  /// Error saat menyimpan.
  final Object? error;

  /// Profil yang dikembalikan saat memuat.
  ProfileData profile;

  /// Error saat memuat (diatur ke null untuk mensimulasikan retry berhasil).
  Object? loadError;

  /// Jika diisi, `fetchProfile` menunggu sampai completer selesai.
  Completer<void>? loadGate;

  int loadCalls = 0;
  int calls = 0;
  String? savedName;
  String? savedPhone;

  @override
  Future<ProfileData> fetchProfile() async {
    loadCalls++;
    await loadGate?.future;
    if (loadError != null) throw loadError!;
    return profile;
  }

  @override
  Future<void> updateProfile(String name, String? phone) async {
    calls++;
    savedName = name;
    savedPhone = phone;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (error != null) throw error!;
  }
}

void main() {
  Future<void> pumpForm(
    WidgetTester tester, {
    required FakeProfileRepository repository,
    VoidCallback? onSaveSuccess,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [profileRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProfileForm(onSaveSuccess: onSaveSuccess),
            ),
          ),
        ),
      ),
    );
  }

  final nameField = find.byKey(const Key('profile_name_field'));
  final phoneField = find.byKey(const Key('profile_phone_field'));
  final saveButton = find.byKey(const Key('profile_save_button'));

  testWidgets('nama kosong menampilkan error dan repository tidak dipanggil',
      (tester) async {
    final repo = FakeProfileRepository();
    await pumpForm(tester, repository: repo);

    await tester.tap(saveButton);
    await tester.pump();

    expect(find.text('Nama wajib diisi'), findsOneWidget);
    expect(repo.calls, 0);
  });

  testWidgets('telepon bukan angka menampilkan error validasi',
      (tester) async {
    final repo = FakeProfileRepository();
    await pumpForm(tester, repository: repo);

    await tester.enterText(nameField, 'Hengky');
    await tester.enterText(phoneField, '0812abc');
    await tester.tap(saveButton);
    await tester.pump();

    expect(find.text('Nomor telepon harus berupa angka'), findsOneWidget);
    expect(repo.calls, 0);
  });

  testWidgets(
      'input valid: loading tampil, data ter-trim dikirim, callback sukses dipanggil',
      (tester) async {
    final repo = FakeProfileRepository();
    var successCount = 0;
    await pumpForm(
      tester,
      repository: repo,
      onSaveSuccess: () => successCount++,
    );

    await tester.enterText(nameField, '  Hengky  ');
    await tester.enterText(phoneField, '   ');
    await tester.tap(saveButton);
    await tester.pump();

    // Status loading saat request berjalan
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();

    expect(repo.calls, 1);
    expect(repo.savedName, 'Hengky');
    expect(repo.savedPhone, isNull);
    expect(successCount, 1);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('repository gagal: SnackBar merah tampil tanpa prefix Exception',
      (tester) async {
    final repo = FakeProfileRepository(
      error: Exception('Gagal memperbarui profil di database: timeout'),
    );
    var successCount = 0;
    await pumpForm(
      tester,
      repository: repo,
      onSaveSuccess: () => successCount++,
    );

    await tester.enterText(nameField, 'Hengky');
    await tester.enterText(phoneField, '081234567890');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(repo.savedPhone, '081234567890');
    expect(successCount, 0);
    expect(
      find.text('Gagal memperbarui profil di database: timeout'),
      findsOneWidget,
    );
    final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(snackBar.backgroundColor, AppPalette.light.dangerFill);
  });

  group('ProfileRepository.saveErrorMessage', () {
    test('error jaringan (offline) -> pesan ramah, bukan teks mentah', () {
      final message = ProfileRepository.saveErrorMessage(Exception(
        "ClientException with SocketException: Failed host lookup: "
        "'abc.supabase.co' (OS Error: No address associated with hostname, "
        'errno = 7), uri=https://abc.supabase.co/rest/v1/users?id=eq.1',
      ));
      expect(message,
          'Gagal menyimpan profil. ${AuthService.networkErrorMessage}');
      expect(message, isNot(contains('supabase.co')));
    });

    test('error lain tetap memakai pesannya', () {
      expect(
        ProfileRepository.saveErrorMessage(
            Exception('Gagal memperbarui profil: sesi login tidak ditemukan.')),
        'Gagal memperbarui profil: sesi login tidak ditemukan.',
      );
    });
  });
}
