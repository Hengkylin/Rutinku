import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/screens/dashboard_screen.dart';

/// Status bar Dashboard: ikon jam/baterai/sinyal harus kontras dengan latar,
/// di tema terang maupun gelap.
/// Bug: setelah membuka layar lain lalu kembali ke Tugas, ikon status bar
/// tertinggal putih dan tidak terlihat.
void main() {
  test('tema terang: ikon status bar gelap', () {
    final style = dashboardStatusBarStyle(Brightness.light);
    expect(style.statusBarIconBrightness, Brightness.dark);
    expect(style.statusBarBrightness, Brightness.light);
    expect(style.statusBarColor, Colors.transparent);
  });

  test('tema gelap: ikon status bar terang', () {
    final style = dashboardStatusBarStyle(Brightness.dark);
    expect(style.statusBarIconBrightness, Brightness.light);
    expect(style.statusBarBrightness, Brightness.dark);
    expect(style.statusBarColor, Colors.transparent);
  });

  test('DashboardScreen membungkus Scaffold dengan AnnotatedRegion', () {
    final source =
        File('lib/screens/dashboard_screen.dart').readAsStringSync();
    expect(source, contains('AnnotatedRegion<SystemUiOverlayStyle>('));
    expect(source, contains('value: dashboardStatusBarStyle('));
  });
}
