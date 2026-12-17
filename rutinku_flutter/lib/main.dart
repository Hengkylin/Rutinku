import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'services/app_logger.dart';
import 'services/notification_service.dart';
import 'services/secure_session_storage.dart';

const _supabaseUrl = 'https://vlwkzlbyxnxqnflbjuap.supabase.co';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Log disiapkan paling awal agar error saat start-up ikut tercatat.
  await AppLogger.init();
  AppLogger.installErrorHandlers();
  await AppLogger.logStartup();
  final log = AppLogger.get('main');

  // Inisialisasi Supabase (Autentikasi & Cloud Sync). `debug: false` karena
  // log Supabase sudah diteruskan oleh AppLogger (menghindari baris ganda).
  // Sesi login (access & refresh token) disimpan terenkripsi lewat Android
  // Keystore, bukan teks biasa di SharedPreferences (P12).
  try {
    await Supabase.initialize(
      url: _supabaseUrl,
      publishableKey: 'sb_publishable_3ZAEbf26hWeNslmmYvYYKg_feKdqK_O',
      debug: false,
      authOptions: FlutterAuthClientOptions(
        localStorage: SecureSessionStorage(
          persistSessionKey: SecureSessionStorage.keyForUrl(_supabaseUrl),
        ),
      ),
    );
    log.info('Supabase siap');
  } catch (e, s) {
    log.severe('Gagal inisialisasi Supabase', e, s);
    rethrow;
  }

  // Inisialisasi Smart Reminder & minta izin notifikasi
  final notificationService = NotificationService();
  await notificationService.init();
  await notificationService.requestPermission();

  // Bungkus App() dengan ProviderScope
  runApp(const ProviderScope(child: App()));
}
