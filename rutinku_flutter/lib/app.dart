import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'notifiers/theme_mode_notifier.dart';
import 'routes/app_routes.dart';
import 'screens/login_screen.dart';
import 'screens/main_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/app_logger.dart';
import 'services/auth_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_snackbar.dart';

/// Akar aplikasi. Harus berada di dalam `ProviderScope` karena tema aktif
/// dibaca dari [themeModeProvider].
class App extends ConsumerStatefulWidget {
  const App({super.key, this.home, this.authService});

  /// Override opsional (mis. untuk pengujian). Jika null, home ditentukan
  /// dari status login Supabase.
  final Widget? home;

  /// Override opsional (mis. mock saat pengujian).
  final AuthService? authService;

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  /// Dipakai untuk menampilkan pesan dari luar widget tree (listener auth).
  final _navigatorKey = GlobalKey<NavigatorState>();

  late final AuthService _auth = widget.authService ?? AuthService();
  StreamSubscription<AuthState>? _authSubscription;

  /// Halaman awal ditentukan sekali saat aplikasi dibuka. Mengganti tema
  /// menggambar ulang MaterialApp dan tidak boleh memindahkan pengguna.
  late final Widget _home = widget.home ??
      (ref.read(onboardingPendingProvider)
          ? OnboardingScreen(next: (_) => _startScreen())
          : _startScreen());

  Widget _startScreen() =>
      _currentUser == null ? const LoginScreen() : const MainScreen();

  User? get _currentUser {
    try {
      return _auth.currentUser;
    } catch (_) {
      return null; // Supabase belum diinisialisasi (mis. saat pengujian).
    }
  }

  @override
  void initState() {
    super.initState();
    _listenAuthStateChanges();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  /// Hanya mendengarkan *error* auth. Event sukses (mis. passwordRecovery
  /// dari verifikasi kode reset) tidak memicu navigasi di sini: layar
  /// Masukkan Kode yang membuka Password Baru, agar tidak terbuka dua kali.
  void _listenAuthStateChanges() {
    try {
      _authSubscription = _auth.onAuthStateChange.listen(
        (_) {},
        // Error stream auth tidak boleh membuat aplikasi crash. Error dari
        // link email (mis. link verifikasi pendaftaran kedaluwarsa)
        // ditampilkan ke pengguna; error lain (mis. refresh token
        // kedaluwarsa) diabaikan karena sesi akan diminta ulang lewat Login.
        onError: _onAuthError,
      );
    } catch (_) {
      // Supabase belum diinisialisasi (mis. saat pengujian).
    }
  }

  void _onAuthError(Object error) {
    final message = AuthService.linkErrorMessage(error);
    // Semua error dicatat (termasuk yang tidak ditampilkan ke pengguna).
    AppLogger.get('auth')
        .warning('Error dari stream auth (ditampilkan: ${message != null})', error);
    if (message == null) return;

    final context = _navigatorKey.currentContext;
    if (context == null) {
      // Error datang sebelum Navigator siap (cold start dari link email).
      WidgetsBinding.instance.addPostFrameCallback((_) => _onAuthError(error));
      return;
    }
    showAppSnackBar(context, message, isError: true);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'RutinKu',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      // Teks bawaan Material (pemilih jam, tooltip, menu salin) berbahasa
      // Indonesia, sama dengan teks aplikasi.
      locale: const Locale('id'),
      supportedLocales: const [Locale('id')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: _home,
      routes: AppRoutes.routes,
    );
  }
}
