import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/screens/dashboard_screen.dart';

/// Status bar Dashboard: ikon jam/baterai/sinyal harus gelap di latar terang.
/// Bug: setelah membuka Kalender/Analitik/Milikku (AppBar navy -> ikon putih)
/// lalu kembali ke Tugas, ikon status bar ikut putih dan tidak terlihat.
void main() {
  test('gaya status bar Dashboard memakai ikon gelap', () {
    expect(dashboardStatusBarStyle.statusBarIconBrightness, Brightness.dark);
    expect(dashboardStatusBarStyle.statusBarBrightness, Brightness.light);
    expect(dashboardStatusBarStyle.statusBarColor, Colors.transparent);
  });

  test('DashboardScreen membungkus Scaffold dengan AnnotatedRegion', () {
    final source =
        File('lib/screens/dashboard_screen.dart').readAsStringSync();
    expect(source, contains('AnnotatedRegion<SystemUiOverlayStyle>('));
    expect(source, contains('value: dashboardStatusBarStyle'));
  });
}
