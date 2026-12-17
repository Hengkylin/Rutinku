import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/services/secure_session_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// [SecretStore] palsu di memori; bisa dibuat gagal untuk menguji error.
class FakeSecretStore implements SecretStore {
  final Map<String, String> values = {};
  bool fail = false;

  void _check() {
    if (fail) throw Exception('Keystore tidak tersedia');
  }

  @override
  Future<String?> read(String key) async {
    _check();
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    _check();
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _check();
    values.remove(key);
  }
}

/// P12 — Risiko: token login Supabase tersimpan sebagai teks biasa di
/// SharedPreferences dan data aplikasi ikut backup Android.
void main() {
  const key = 'sb-vlwkzlbyxnxqnflbjuap-auth-token';
  const session = '{"access_token":"akses-rahasia","refresh_token":"refresh-rahasia"}';
  late FakeSecretStore store;
  late SecureSessionStorage storage;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store = FakeSecretStore();
    storage = SecureSessionStorage(persistSessionKey: key, store: store);
  });

  Future<SharedPreferences> prefs() => SharedPreferences.getInstance();

  group('SecureSessionStorage (sesi login terenkripsi)', () {
    test('kunci sesi sama dengan kunci bawaan supabase_flutter', () {
      expect(
        SecureSessionStorage.keyForUrl('https://vlwkzlbyxnxqnflbjuap.supabase.co'),
        key,
      );
    });

    test('sesi disimpan di penyimpanan aman, tidak di SharedPreferences',
        () async {
      await storage.initialize();
      await storage.persistSession(session);

      expect(store.values[key], session);
      expect((await prefs()).getKeys(), isEmpty,
          reason: 'token tidak boleh tertulis sebagai teks biasa');
      expect(await storage.hasAccessToken(), isTrue);
      expect(await storage.accessToken(), session);
    });

    test('sesi lama (teks biasa) dipindahkan lalu dihapus dari SharedPreferences',
        () async {
      SharedPreferences.setMockInitialValues({key: session});

      await storage.initialize();

      expect(store.values[key], session, reason: 'pengguna tetap login');
      expect((await prefs()).containsKey(key), isFalse);
    });

    test('migrasi tidak menimpa sesi terenkripsi yang lebih baru', () async {
      SharedPreferences.setMockInitialValues({key: 'sesi-lama'});
      store.values[key] = 'sesi-baru';

      await storage.initialize();

      expect(store.values[key], 'sesi-baru');
      expect((await prefs()).containsKey(key), isFalse);
    });

    test('data lain di SharedPreferences tidak disentuh', () async {
      SharedPreferences.setMockInitialValues(
          {key: session, 'rutinku_habits': '[]'});

      await storage.initialize();

      expect((await prefs()).getString('rutinku_habits'), '[]');
    });

    test('logout menghapus sesi dari penyimpanan aman dan sisa teks biasa',
        () async {
      store.values[key] = session;
      SharedPreferences.setMockInitialValues({key: session});

      await storage.removePersistedSession();

      expect(store.values, isEmpty);
      expect((await prefs()).containsKey(key), isFalse);
      expect(await storage.hasAccessToken(), isFalse);
    });

    test('Keystore gagal: tidak crash dan tidak jatuh ke teks biasa', () async {
      store.fail = true;

      await storage.initialize();
      await storage.persistSession(session);

      expect(await storage.accessToken(), isNull);
      expect(await storage.hasAccessToken(), isFalse);
      expect((await prefs()).getKeys(), isEmpty);
      await storage.removePersistedSession(); // tidak melempar
    });

    test('migrasi gagal karena Keystore: sesi lama tetap ada (tidak hilang)',
        () async {
      SharedPreferences.setMockInitialValues({key: session});
      store.fail = true;

      await storage.initialize();

      expect((await prefs()).getString(key), session);
    });
  });

  group('AndroidManifest: data aplikasi tidak ikut backup', () {
    // `flutter test` berjalan dari folder proyek (rutinku_flutter/).
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

    test('backup Android dimatikan', () {
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:fullBackupContent="false"'));
    });

    test('Android 12+: aturan ekstraksi data mengecualikan semua data', () {
      expect(manifest,
          contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
      final rules = File(
              'android/app/src/main/res/xml/data_extraction_rules.xml')
          .readAsStringSync();
      for (final section in ['cloud-backup', 'device-transfer']) {
        final start = rules.indexOf('<$section>');
        final end = rules.indexOf('</$section>');
        expect(start, isNonNegative, reason: '<$section> wajib ada');
        final body = rules.substring(start, end);
        for (final domain in ['root', 'file', 'database', 'sharedpref']) {
          expect(body, contains('<exclude domain="$domain"'),
              reason: '$section harus mengecualikan $domain');
        }
      }
    });
  });
}
