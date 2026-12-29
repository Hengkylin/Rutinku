import 'package:shared_preferences/shared_preferences.dart';

import 'app_logger.dart';

/// Catatan di HP apakah panduan awal sudah pernah selesai atau dilewati.
/// Milik HP, bukan akun: login dengan akun lain tidak mengulang panduan.
abstract final class OnboardingStore {
  static final _log = AppLogger.get('panduan');

  static const doneKey = 'rutinku_onboarding_done';

  /// Catatan yang tidak terbaca dianggap selesai, supaya masalah penyimpanan
  /// tidak menahan pengguna di panduan setiap kali membuka aplikasi.
  static Future<bool> isDone() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(doneKey) ?? false;
    } catch (e, s) {
      _log.warning('Catatan panduan gagal dibaca', e, s);
      return true;
    }
  }

  static Future<void> markDone() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(doneKey, true);
    } catch (e, s) {
      _log.warning('Catatan panduan gagal disimpan', e, s);
    }
  }
}
