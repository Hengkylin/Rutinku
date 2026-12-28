import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_logger.dart';

/// Pilihan tersimpan yang dibaca `main()` sebelum layar pertama.
final initialDefaultReminderProvider = Provider<String?>((ref) => null);

/// Jam pengingat ("HH:mm") yang terisi otomatis di form tambah rutinitas;
/// `null` = tanpa pengingat. Rutinitas yang sudah ada tidak ikut berubah.
final defaultReminderProvider =
    NotifierProvider<DefaultReminderNotifier, String?>(
        DefaultReminderNotifier.new);

class DefaultReminderNotifier extends Notifier<String?> {
  static const storageKey = 'rutinku_default_reminder';
  static final _log = AppLogger.get('pengingat');
  static final _format = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  @override
  String? build() => ref.watch(initialDefaultReminderProvider);

  /// Langsung berlaku; penyimpanan menyusul. Jika gagal disimpan, pilihan
  /// bertahan sampai aplikasi ditutup dan penyebabnya masuk log.
  Future<void> select(String? time) async {
    if (time == state) return;
    state = time;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (time == null) {
        await prefs.remove(storageKey);
      } else {
        await prefs.setString(storageKey, time);
      }
    } catch (e, s) {
      _log.warning('Jam pengingat bawaan gagal disimpan', e, s);
    }
  }

  /// Pilihan yang tersimpan di HP; nilai rusak dianggap tidak ada.
  static Future<String?> loadSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final time = prefs.getString(storageKey);
      return time != null && _format.hasMatch(time) ? time : null;
    } catch (e, s) {
      _log.warning('Jam pengingat bawaan gagal dibaca', e, s);
      return null;
    }
  }
}
