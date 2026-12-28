import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'notifiers/default_reminder_notifier.dart';
import 'notifiers/theme_mode_notifier.dart';
import 'screens/onboarding_screen.dart';
import 'services/app_logger.dart';
import 'services/notification_service.dart';
import 'services/onboarding_store.dart';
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
    // Tidak dilempar ulang: tanpa runApp() pengguna hanya melihat layar
    // kosong. Aplikasi tetap terbuka di halaman Login dengan pesan galat.
    log.severe('Gagal inisialisasi Supabase', e, s);
  }

  // Zona waktu & plugin notifikasi harus siap sebelum rutinitas menjadwalkan
  // pengingat. Kegagalannya tidak boleh menahan aplikasi terbuka.
  final notificationService = NotificationService();
  try {
    await notificationService.init();
  } catch (e, s) {
    log.severe('Gagal menyiapkan notifikasi', e, s);
  }

  final themeMode = await ThemeModeNotifier.loadSaved();
  final defaultReminder = await DefaultReminderNotifier.loadSaved();
  final onboardingPending = !await OnboardingStore.isDone();

  runApp(
    ProviderScope(
      overrides: [
        initialThemeModeProvider.overrideWithValue(themeMode),
        initialDefaultReminderProvider.overrideWithValue(defaultReminder),
        onboardingPendingProvider.overrideWithValue(onboardingPending),
      ],
      child: const App(),
    ),
  );

  // Izin diminta setelah layar pertama tampil. Sebelumnya dialog izin menahan
  // runApp(), jadi pengguna ditanya di atas layar kosong. Saat panduan awal
  // tampil, panduan itu yang menjelaskan dan memintanya.
  if (onboardingPending) return;
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(notificationService.requestPermission()),
  );
}
