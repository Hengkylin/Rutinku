import 'dart:io';

import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../models/app_version.dart';
import '../models/update_problem.dart';
import 'app_logger.dart';

/// Hasil pemasangan dari Android. Nama nilainya sama dengan yang dikirim
/// `AppUpdater.kt`.
enum InstallResult {
  success,
  cancelled,
  blocked,
  conflict,
  incompatible,
  invalid,
  storage,
  failed;

  /// `null` jika berhasil.
  UpdateProblem? get problem => switch (this) {
        success => null,
        cancelled => UpdateProblem.installCancelled,
        blocked => UpdateProblem.installBlocked,
        conflict => UpdateProblem.signatureMismatch,
        incompatible => UpdateProblem.incompatibleAndroid,
        invalid => UpdateProblem.corrupted,
        storage => UpdateProblem.storage,
        failed => UpdateProblem.installFailed,
      };
}

/// Isi APK dibandingkan dengan aplikasi yang terpasang.
class ApkInfo {
  const ApkInfo({
    required this.packageName,
    required this.installedPackageName,
    required this.versionName,
    required this.versionCode,
    required this.installedVersionCode,
    required this.minSdk,
    required this.deviceSdk,
    required this.sameSignature,
  });

  factory ApkInfo.fromMap(Map<Object?, Object?> map) => ApkInfo(
        packageName: map['packageName'] as String?,
        installedPackageName: map['installedPackageName'] as String?,
        versionName: map['versionName'] as String?,
        versionCode: map['versionCode'] as int? ?? 0,
        installedVersionCode: map['installedVersionCode'] as int? ?? 0,
        minSdk: map['minSdk'] as int? ?? 0,
        deviceSdk: map['deviceSdk'] as int? ?? 0,
        sameSignature: map['sameSignature'] as bool?,
      );

  final String? packageName;
  final String? installedPackageName;
  final String? versionName;
  final int versionCode;
  final int installedVersionCode;
  final int minSdk;
  final int deviceSdk;

  /// `null` jika Android tidak bisa membaca tanda tangannya; keputusan
  /// akhirnya tetap di pemasang Android.
  final bool? sameSignature;

  /// Alasan APK ini tidak boleh dipasang sebagai [expected], atau `null`.
  UpdateProblem? problemFor(AppVersion expected) {
    final sameApp = packageName != null && packageName == installedPackageName;
    // Tanpa pemeriksaan nama versi, rilis yang salah isi akan ditawarkan
    // terus-menerus walaupun sudah dipasang.
    final sameVersion = AppVersion.tryParse(versionName)?.name == expected.name;
    if (!sameApp || !sameVersion || versionCode < installedVersionCode) {
      return UpdateProblem.wrongApk;
    }
    if (minSdk > deviceSdk) return UpdateProblem.incompatibleAndroid;
    if (sameSignature == false) return UpdateProblem.signatureMismatch;
    return null;
  }
}

/// Jembatan ke Android untuk memasang update (`AppUpdater.kt`). Pemasangan
/// selalu lewat dialog konfirmasi Android.
class AppUpdater {
  AppUpdater({this.channel = const MethodChannel(channelName)});

  static const channelName = 'rutinku/app_update';
  static final _log = AppLogger.get('update');

  final MethodChannel channel;

  bool get isSupported => Platform.isAndroid;

  Future<AppVersion> installedVersion() async {
    final info = await PackageInfo.fromPlatform();
    return AppVersion.tryParse('${info.version}+${info.buildNumber}') ??
        AppVersion.tryParse(info.version) ??
        (throw FormatException('Versi aplikasi tidak dikenal', info.version));
  }

  /// Apakah pengguna sudah mengizinkan RutinKu memasang aplikasi.
  Future<bool> canInstall() async =>
      await channel.invokeMethod<bool>('canInstall') ?? false;

  /// Membuka halaman izin Android dan menunggu pengguna kembali.
  Future<bool> requestPermission() async =>
      await channel.invokeMethod<bool>('requestPermission') ?? false;

  /// Melempar [UpdateException] jika APK di [path] tidak cocok untuk HP ini.
  Future<void> verify(String path, AppVersion expected) async {
    final map = await channel.invokeMapMethod<Object?, Object?>(
      'inspect',
      {'path': path},
    );
    // Sidik jari berkas sudah cocok, jadi APK yang tidak terbaca berarti
    // Android di HP ini terlalu lama untuk membacanya, bukan berkas rusak.
    final problem = map == null
        ? UpdateProblem.incompatibleAndroid
        : ApkInfo.fromMap(map).problemFor(expected);
    if (problem == null) return;
    _log.warning('APK $expected ditolak: ${problem.name}, isi: $map');
    throw UpdateException(problem);
  }

  /// Menyerahkan APK ke pemasang Android. Selesai saat pengguna membatalkan
  /// atau pemasangan gagal; jika berhasil, Android menutup aplikasi ini.
  Future<InstallResult> install(String path) async {
    final map = await channel.invokeMapMethod<String, Object?>(
      'install',
      {'path': path},
    );
    final status = map?['status'];
    _log.info('Hasil pemasangan: $status ${map?['message'] ?? ''}');
    return InstallResult.values.asNameMap()[status] ?? InstallResult.failed;
  }
}
