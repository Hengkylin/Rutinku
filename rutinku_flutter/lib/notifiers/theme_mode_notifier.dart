import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_logger.dart';

/// Pilihan tema tersimpan yang dibaca `main()` sebelum frame pertama, agar
/// aplikasi tidak sempat berkedip dari terang ke gelap saat dibuka.
final initialThemeModeProvider = Provider<ThemeMode>((ref) => ThemeMode.system);

/// Tema aktif: ikut sistem (bawaan), terang, atau gelap.
final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const storageKey = 'rutinku_theme_mode';
  static final _log = AppLogger.get('tema');

  @override
  ThemeMode build() => ref.watch(initialThemeModeProvider);

  /// Tema langsung berganti; penyimpanan menyusul. Jika gagal disimpan, tema
  /// tetap terpasang sampai aplikasi ditutup dan penyebabnya masuk log.
  Future<void> select(ThemeMode mode) async {
    if (mode == state) return;
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, mode.name);
    } catch (e, s) {
      _log.warning('Pilihan tema gagal disimpan', e, s);
    }
  }

  /// Pilihan yang tersimpan di HP; nilai kosong/tak dikenal = ikut sistem.
  static Future<ThemeMode> loadSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return parse(prefs.getString(storageKey));
    } catch (e, s) {
      _log.warning('Pilihan tema gagal dibaca', e, s);
      return ThemeMode.system;
    }
  }

  static ThemeMode parse(String? value) => ThemeMode.values.firstWhere(
        (mode) => mode.name == value,
        orElse: () => ThemeMode.system,
      );
}
