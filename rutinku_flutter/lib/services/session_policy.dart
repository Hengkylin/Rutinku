import 'package:shared_preferences/shared_preferences.dart';

import 'app_logger.dart';

/// Batas umur sesi login.
///
/// Supabase memakai dua token: *access token* (JWT, berlaku ±1 jam) yang
/// diperbarui otomatis memakai *refresh token*. Tanpa batas tambahan, refresh
/// token membuat pengguna tetap login selamanya. Kebijakan ini menambahkan
/// batas mutlak: [maxAge] setelah login, sesi dianggap kedaluwarsa dan
/// pengguna di-logout otomatis (token dihapus), lalu harus login ulang.
///
/// Waktu mulai sesi dicatat saat login berhasil (termasuk masuk lewat kode
/// reset password) dan dihapus saat logout.
abstract final class SessionPolicy {
  static final _log = AppLogger.get('sesi');

  /// Kunci SharedPreferences: waktu mulai sesi (ISO-8601).
  static const startedAtKey = 'rutinku_session_started_at';

  /// Default 7 hari. Untuk demo/uji di HP bisa diperpendek tanpa mengubah
  /// kode: `flutter run --dart-define=SESSION_MAX_AGE_MINUTES=2`.
  static const _overrideMinutes =
      int.fromEnvironment('SESSION_MAX_AGE_MINUTES');

  static const Duration maxAge = _overrideMinutes > 0
      ? Duration(minutes: _overrideMinutes)
      : Duration(days: 7);

  /// Kapan sesi yang dimulai pada [startedAt] berakhir.
  static DateTime expiresAt(DateTime startedAt) => startedAt.add(maxAge);

  /// `true` jika sesi yang dimulai pada [startedAt] sudah kedaluwarsa.
  static bool isExpired(DateTime startedAt, DateTime now) =>
      !now.isBefore(expiresAt(startedAt));

  /// Mencatat awal sesi baru (dipanggil setelah login berhasil).
  static Future<void> markStarted(DateTime now) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(startedAtKey, now.toIso8601String());
      _log.info('Sesi dimulai, berakhir ${expiresAt(now).toIso8601String()}');
    } catch (e, s) {
      _log.warning('Gagal mencatat awal sesi', e, s);
    }
  }

  /// Waktu mulai sesi, atau `null` jika belum tercatat.
  static Future<DateTime?> startedAt() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(startedAtKey);
      return raw == null ? null : DateTime.tryParse(raw);
    } catch (e, s) {
      _log.warning('Gagal membaca awal sesi', e, s);
      return null;
    }
  }

  /// Menghapus catatan sesi (dipanggil saat logout).
  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(startedAtKey);
    } catch (e, s) {
      _log.warning('Gagal menghapus catatan sesi', e, s);
    }
  }

  /// Pesan untuk pengguna setelah logout otomatis.
  static String get expiredMessage =>
      'Sesi login sudah berakhir (${describeMaxAge()}). Silakan login lagi.';

  /// "7 hari", "3 hari", atau "2 menit" (mode demo).
  static String describeMaxAge() => maxAge.inDays >= 1 &&
          maxAge.inHours % 24 == 0
      ? '${maxAge.inDays} hari'
      : '${maxAge.inMinutes} menit';
}
