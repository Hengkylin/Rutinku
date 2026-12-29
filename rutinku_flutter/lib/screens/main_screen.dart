import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifiers/assistant_notifier.dart';
import '../notifiers/auto_sync_notifier.dart';
import '../notifiers/habit_notifier.dart';
import '../notifiers/nav_notifier.dart';
import '../notifiers/today_notifier.dart';
import '../notifiers/update_notifier.dart';
import '../services/app_logger.dart';
import '../services/auth_service.dart';
import '../services/session_policy.dart';
import '../theme/app_palette.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/update_sheet.dart';
import 'analytics_screen.dart';
import 'assistant_screen.dart';
import 'calendar_screen.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';
import 'profile_screen.dart';

export '../notifiers/nav_notifier.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key, this.authService});

  /// Override opsional (mis. mock saat pengujian).
  final AuthService? authService;

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen>
    with WidgetsBindingObserver {
  static final _log = AppLogger.get('sesi');

  late final AuthService _auth = widget.authService ?? AuthService();

  /// Membangunkan pemeriksaan tepat saat sesi berakhir (aplikasi terbuka).
  Timer? _expiryTimer;
  bool _expiring = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Diperiksa saat aplikasi dibuka (cold start) ...
    WidgetsBinding.instance.addPostFrameCallback((_) => _onForeground());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _expiryTimer?.cancel();
    super.dispose();
  }

  // ... dan setiap kali aplikasi kembali dari latar belakang.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _onForeground();
  }

  void _onForeground() {
    unawaited(_checkSessionThenReminders());
    unawaited(_checkUpdate());
  }

  /// Berurutan: jika sesi habis, pengingat akun ini dibatalkan oleh logout dan
  /// tidak boleh dijadwalkan lagi.
  Future<void> _checkSessionThenReminders() async {
    await _checkSession();
    if (!mounted || _expiring) return;
    await ref.read(reminderRefreshProvider)();
  }

  /// Mengecek versi baru tanpa menahan aplikasi. Lembar update tidak dibuka
  /// di atas form atau dialog yang sedang dipakai; tandanya tetap ada di
  /// Milikku.
  Future<void> _checkUpdate() async {
    final shouldTell =
        await ref.read(updateProvider.notifier).checkAutomatically();
    if (!shouldTell || !mounted || _expiring) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    await UpdateSheet.show(context);
  }

  bool get _loggedIn {
    try {
      return _auth.currentUser != null;
    } catch (_) {
      return false; // Supabase belum diinisialisasi (mis. saat pengujian).
    }
  }

  /// Batas umur sesi (token): lewat [SessionPolicy.maxAge] sejak login →
  /// logout otomatis. Sesi lama yang belum punya catatan (login sebelum
  /// fitur ini ada) mulai dihitung sekarang.
  Future<void> _checkSession() async {
    if (!mounted || _expiring || !_loggedIn) return;
    final now = ref.read(clockProvider)();
    var startedAt = await SessionPolicy.startedAt();
    if (startedAt == null) {
      await SessionPolicy.markStarted(now);
      startedAt = now;
    }
    if (!mounted) return;
    if (SessionPolicy.isExpired(startedAt, now)) {
      await _expire();
      return;
    }
    _expiryTimer?.cancel();
    _expiryTimer = Timer(
      SessionPolicy.expiresAt(startedAt).difference(now),
      _checkSession,
    );
  }

  Future<void> _expire() async {
    _expiring = true;
    _log.info('Sesi kedaluwarsa (${SessionPolicy.describeMaxAge()}), logout otomatis');
    // Sama seperti logout manual: kirim perubahan tertunda & simpan data
    // lokal milik akun ini sebelum token dihapus.
    await ref.read(autoSyncProvider.notifier).prepareLogout();
    try {
      await _auth.logout();
    } catch (e, s) {
      // Mis. offline: token lokal tetap dihapus oleh Supabase.
      _log.warning('Logout otomatis: gagal menghubungi server', e, s);
    }
    if (!mounted) return;
    showAppSnackBar(context, SessionPolicy.expiredMessage, isError: true);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(bottomNavIndexProvider);
    // Sinkron otomatis ke Supabase aktif selama pengguna login (MainScreen).
    ref.watch(autoSyncProvider);
    // Percakapan asisten bertahan selama MainScreen terbuka (lihat
    // AssistantNotifier).
    ref.listen(assistantProvider, (_, _) {});

    final hasUpdate =
        ref.watch(updateProvider.select((update) => update.release != null));

    // Urutan sama dengan [MainTab] dan [_destinations].
    final screens = const [
      DashboardScreen(),
      CalendarScreen(),
      AnalyticsScreen(),
      AssistantScreen(),
      ProfileScreen(),
    ];

    void select(int index) =>
        ref.read(bottomNavIndexProvider.notifier).state = index;

    // Layout adaptif (P8): layar lebar (>= 600 dp: tablet, HP landscape)
    // memakai NavigationRail di samping agar tinggi layar tidak terpakai
    // bar bawah; layar sempit memakai NavigationBar di bawah.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= wideLayoutBreakpoint) {
          return Scaffold(
            body: Row(
              children: [
                SafeArea(
                  right: false,
                  child: NavigationRail(
                    key: const Key('main_navigation_rail'),
                    // HP landscape: lima tujuan bisa lebih tinggi dari layar.
                    scrollable: true,
                    selectedIndex: currentIndex,
                    onDestinationSelected: select,
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (final d in _destinations)
                        NavigationRailDestination(
                          icon: _tabIcon(d, hasUpdate: hasUpdate),
                          selectedIcon: Icon(d.selectedIcon),
                          label: Text(d.label),
                        ),
                    ],
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: screens[currentIndex]),
              ],
            ),
          );
        }
        return Scaffold(
          body: screens[currentIndex],
          bottomNavigationBar: NavigationBar(
            key: const Key('main_navigation_bar'),
            selectedIndex: currentIndex,
            onDestinationSelected: select,
            destinations: [
              for (final d in _destinations)
                NavigationDestination(
                  icon: _tabIcon(d, hasUpdate: hasUpdate),
                  selectedIcon: Icon(d.selectedIcon),
                  label: d.label,
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Ikon tab; Milikku diberi titik selama ada update yang belum dipasang.
Widget _tabIcon(_Destination destination, {required bool hasUpdate}) {
  if (!hasUpdate || destination != _destinations[MainTab.profile.index]) {
    return Icon(destination.icon);
  }
  return Builder(
    builder: (context) => Badge(
      key: const Key('update_badge'),
      backgroundColor: AppPalette.of(context).warning,
      smallSize: 8,
      child: Icon(destination.icon, semanticLabel: 'Ada update aplikasi'),
    ),
  );
}

/// Lebar minimum (dp) untuk memakai NavigationRail di samping.
const double wideLayoutBreakpoint = 600;

class _Destination {
  const _Destination(this.icon, this.selectedIcon, this.label);

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

const _destinations = [
  _Destination(Icons.assignment_outlined, Icons.assignment, 'Tugas'),
  _Destination(
    Icons.calendar_month_outlined,
    Icons.calendar_month,
    'Kalender',
  ),
  _Destination(Icons.bar_chart_rounded, Icons.bar_chart_rounded, 'Analitik'),
  _Destination(Icons.forum_outlined, Icons.forum, 'Asisten'),
  _Destination(Icons.person_outline, Icons.person, 'Milikku'),
];
