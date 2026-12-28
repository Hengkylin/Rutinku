import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rutinku_flutter/theme/app_palette.dart';
import 'package:rutinku_flutter/screens/reminder_screen.dart';
import 'package:rutinku_flutter/services/notification_service.dart';
import 'package:rutinku_flutter/utils/camera_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockImagePicker extends Mock implements ImagePicker {}

class MockNotificationService extends Mock implements NotificationService {}

/// Pertemuan 7: penanganan izin & pembatalan pada advanced feature
/// Kamera ("Abadikan Momen") dan Notifikasi (pengingat).
void main() {
  setUpAll(() => registerFallbackValue(ImageSource.camera));

  group('Kamera — CameraHelper.capture', () {
    late MockImagePicker picker;

    void pickReturns(Future<XFile?> Function() answer) {
      when(() => picker.pickImage(
            source: any(named: 'source'),
            imageQuality: any(named: 'imageQuality'),
          )).thenAnswer((_) => answer());
    }

    setUp(() => picker = MockImagePicker());

    test('foto diambil -> disimpan permanen, path dikembalikan', () async {
      pickReturns(() async => XFile('/cache/tmp.jpg'));

      final result = await CameraHelper.capture(
        picker: picker,
        store: (photo) async => '/dokumen/123.jpg',
      );

      expect(result.status, CaptureStatus.saved);
      expect(result.path, '/dokumen/123.jpg');
    });

    test('kamera ditutup tanpa memotret -> dibatalkan, tidak ada file',
        () async {
      pickReturns(() async => null);

      final result = await CameraHelper.capture(picker: picker);

      expect(result.status, CaptureStatus.cancelled);
      expect(result.path, isNull);
    });

    test('izin kamera ditolak -> permissionDenied (tidak crash)', () async {
      pickReturns(() async => throw PlatformException(
            code: 'camera_access_denied',
            message: 'The user did not allow camera access.',
          ));

      final result = await CameraHelper.capture(picker: picker);

      expect(result.status, CaptureStatus.permissionDenied);
      expect(
        CameraHelper.messageFor(result.status, 'Baca Buku'),
        contains('Pengaturan HP'),
      );
    });

    test('error lain (mis. penyimpanan gagal) -> failed', () async {
      pickReturns(() async => XFile('/cache/tmp.jpg'));

      final result = await CameraHelper.capture(
        picker: picker,
        store: (_) async => throw const FileSystemExceptionStub(),
      );

      expect(result.status, CaptureStatus.failed);
    });

    test('setiap hasil punya pesan untuk pengguna', () {
      for (final status in CaptureStatus.values) {
        expect(CameraHelper.messageFor(status, 'Baca Buku'), isNotEmpty);
      }
      expect(
        CameraHelper.messageFor(CaptureStatus.saved, 'Baca Buku'),
        contains('"Baca Buku"'),
      );
    });
  });

  group('Notifikasi — status izin', () {
    test('pesan per status izin', () {
      expect(ReminderScreen.permissionMessage(true), contains('aktif'));
      expect(ReminderScreen.permissionMessage(false), contains('ditolak'));
      expect(ReminderScreen.permissionMessage(null), contains('diperiksa'));
    });

    testWidgets('izin ditolak -> SnackBar merah dengan petunjuk Pengaturan',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final notifications = MockNotificationService();
      when(() => notifications.requestPermission())
          .thenAnswer((_) async => false);

      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: ReminderScreen(notificationService: notifications),
        ),
      ));
      await tester.pumpAndSettle(const Duration(seconds: 3));
      await tester.ensureVisible(
          find.byKey(const Key('reminder_permission_button')));
      await tester.tap(find.byKey(const Key('reminder_permission_button')));
      await tester.pumpAndSettle();

      expect(find.text(ReminderScreen.permissionMessage(false)), findsOneWidget);
      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.backgroundColor, AppPalette.light.dangerFill);
    });
  });
}

/// Pengganti error penyimpanan tanpa menyentuh sistem berkas.
class FileSystemExceptionStub implements Exception {
  const FileSystemExceptionStub();
}
