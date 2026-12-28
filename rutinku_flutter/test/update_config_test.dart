import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/services/app_updater.dart';

/// Bagian fitur update yang tidak bisa dijalankan `flutter test`: manifest,
/// Kotlin, Gradle, dan CI. Yang dijaga hanya hal yang jika hilang membuat
/// update gagal dipasang tanpa terlihat di test lain.
void main() {
  // `flutter test` berjalan dari folder proyek (rutinku_flutter/).
  String read(String path) => File(path).readAsStringSync();

  const app = 'android/app/src/main';
  final manifest = read('$app/AndroidManifest.xml');
  final kotlin =
      read('$app/kotlin/com/example/rutinku_flutter/AppUpdater.kt');

  test('manifest: izin memasang dan penerima status yang tertutup', () {
    expect(manifest,
        contains('android.permission.REQUEST_INSTALL_PACKAGES'));
    expect(
      manifest,
      contains('<receiver android:exported="false" '
          'android:name=".UpdateInstallReceiver" />'),
    );
  });

  test('Kotlin dan Dart memakai nama channel, perintah, dan status yang sama',
      () {
    expect(kotlin, contains('"${AppUpdater.channelName}"'));
    for (final method in [
      'canInstall',
      'requestPermission',
      'inspect',
      'install',
    ]) {
      expect(kotlin, contains('"$method" ->'), reason: method);
    }
    for (final result in InstallResult.values) {
      expect(kotlin, contains('"${result.name}"'), reason: result.name);
    }
  });

  test('build release memakai kunci rilis dari CI jika tersedia', () {
    final gradle = read('android/app/build.gradle.kts');
    final workflow = read('../.github/workflows/flutter-ci.yml');
    for (final name in ['RUTINKU_KEYSTORE_FILE', 'RUTINKU_KEYSTORE_PASSWORD']) {
      expect(gradle, contains(name));
      expect(workflow, contains(name));
    }
    expect(workflow, contains('secrets.RUTINKU_KEYSTORE_BASE64'));
  });
}
