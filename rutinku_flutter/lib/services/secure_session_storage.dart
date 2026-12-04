import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_logger.dart';

/// Penyimpanan kunci-nilai rahasia. Di aplikasi memakai Android Keystore
/// ([KeystoreSecretStore]); di tes diganti versi palsu di memori.
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// [SecretStore] berbasis `flutter_secure_storage`: nilai dienkripsi dengan
/// kunci dari Android Keystore sebelum ditulis ke penyimpanan aplikasi.
class KeystoreSecretStore implements SecretStore {
  const KeystoreSecretStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Tempat Supabase menyimpan sesi login (access token + refresh token).
///
/// Bawaan `supabase_flutter` menyimpan sesi sebagai teks biasa di
/// SharedPreferences, yang bisa terbaca dari backup Android atau di HP yang
/// di-root (risiko P12). Kelas ini menyimpannya terenkripsi di [SecretStore]
/// dan memindahkan sesi lama dari SharedPreferences saat aplikasi dibuka,
/// sehingga pengguna tidak perlu login ulang setelah pembaruan.
///
/// Aturan: token TIDAK PERNAH ditulis ke SharedPreferences dan tidak pernah
/// dicatat ke log. Jika penyimpanan aman gagal, sesi tidak disimpan
/// (pengguna login lagi) — tidak ada fallback ke teks biasa.
class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage({
    required this.persistSessionKey,
    SecretStore? store,
  }) : _store = store ?? const KeystoreSecretStore();

  static final _log = AppLogger.get('session');

  /// Kunci sesi, sama dengan kunci bawaan supabase_flutter
  /// (`sb-<project-ref>-auth-token`) agar sesi lama bisa dipindahkan.
  final String persistSessionKey;
  final SecretStore _store;

  /// Kunci sesi bawaan supabase_flutter untuk [supabaseUrl].
  static String keyForUrl(String supabaseUrl) =>
      'sb-${Uri.parse(supabaseUrl).host.split('.').first}-auth-token';

  @override
  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getString(persistSessionKey);
      if (legacy == null) return;
      // Sesi di penyimpanan aman (jika ada) lebih baru: jangan ditimpa.
      if (await _store.read(persistSessionKey) == null) {
        await _store.write(persistSessionKey, legacy);
      }
      await prefs.remove(persistSessionKey);
      _log.info('Sesi login dipindahkan ke penyimpanan terenkripsi');
    } catch (e, s) {
      _log.warning('Gagal memindahkan sesi login lama', e, s);
    }
  }

  @override
  Future<bool> hasAccessToken() async => (await accessToken()) != null;

  @override
  Future<String?> accessToken() async {
    try {
      return await _store.read(persistSessionKey);
    } catch (e, s) {
      _log.warning('Gagal membaca sesi login terenkripsi', e, s);
      return null;
    }
  }

  @override
  Future<void> persistSession(String persistSessionString) async {
    try {
      await _store.write(persistSessionKey, persistSessionString);
    } catch (e, s) {
      _log.warning('Gagal menyimpan sesi login terenkripsi', e, s);
    }
  }

  @override
  Future<void> removePersistedSession() async {
    try {
      await _store.delete(persistSessionKey);
    } catch (e, s) {
      _log.warning('Gagal menghapus sesi login terenkripsi', e, s);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(persistSessionKey);
    } catch (e, s) {
      _log.warning('Gagal menghapus sesi login lama', e, s);
    }
  }
}
