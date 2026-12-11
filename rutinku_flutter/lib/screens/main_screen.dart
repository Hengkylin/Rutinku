import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../notifiers/auto_sync_notifier.dart';
import 'analytics_screen.dart';
import 'calendar_screen.dart';
import 'dashboard_screen.dart';
import 'profile_screen.dart';
import '../theme/app_colors.dart';

final bottomNavIndexProvider = StateProvider<int>((ref) => 0);

class MainScreen extends ConsumerWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(bottomNavIndexProvider);
    // Sinkron otomatis ke Supabase aktif selama pengguna login (MainScreen).
    ref.watch(autoSyncProvider);

    final screens = const [
      DashboardScreen(),
      CalendarScreen(),
      AnalyticsScreen(),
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
            backgroundColor: AppColors.background,
            body: Row(
              children: [
                SafeArea(
                  right: false,
                  child: NavigationRail(
                    key: const Key('main_navigation_rail'),
                    selectedIndex: currentIndex,
                    onDestinationSelected: select,
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (final d in _destinations)
                        NavigationRailDestination(
                          icon: Icon(d.icon),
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
                  icon: Icon(d.icon),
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
  _Destination(Icons.person_outline, Icons.person, 'Milikku'),
];
