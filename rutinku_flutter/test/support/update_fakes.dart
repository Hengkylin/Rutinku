import 'dart:async';
import 'dart:io';

import 'package:rutinku_flutter/models/app_release.dart';
import 'package:rutinku_flutter/models/app_version.dart';
import 'package:rutinku_flutter/models/update_problem.dart';
import 'package:rutinku_flutter/repositories/update_repository.dart';
import 'package:rutinku_flutter/services/app_updater.dart';

AppRelease testRelease(
  String version, {
  String notes = '• Perbaikan sinkron',
  int size = 61000000,
  String? sha256,
}) =>
    AppRelease(
      version: AppVersion.tryParse(version)!,
      notes: notes,
      apkUrl: Uri.parse('https://github.com/${AppRelease.repository}'
          '/releases/download/v$version/RutinKu-v$version.apk'),
      apkSize: size,
      sha256: sha256 ?? 'a' * 64,
    );

/// GitHub dan folder unduhan tiruan; catatan di SharedPreferences tetap asli.
class FakeUpdateRepository extends UpdateRepository {
  FakeUpdateRepository({this.latest});

  AppRelease? latest;

  /// Dilempar oleh [fetchLatestStable] jika terisi.
  UpdateProblem? fetchProblem;

  /// Dilempar oleh [download] jika terisi.
  UpdateProblem? downloadProblem;

  /// Jika terisi, [fetchLatestStable] menunggu ini dulu.
  Completer<void>? fetchGate;

  /// Jika terisi, unduhan berhenti di setengah jalan sampai ini selesai.
  Completer<void>? downloadGate;

  int fetches = 0;
  int downloads = 0;
  int cleanUps = 0;

  @override
  Future<AppRelease?> fetchLatestStable() async {
    fetches++;
    await fetchGate?.future;
    if (fetchProblem != null) throw UpdateException(fetchProblem!);
    return latest;
  }

  @override
  Future<File> download(
    AppRelease release, {
    required void Function(int received) onProgress,
    Future<void>? cancel,
  }) async {
    downloads++;
    onProgress(release.apkSize ~/ 2);
    final gate = downloadGate;
    if (gate != null) {
      var cancelled = false;
      await Future.any([
        gate.future,
        if (cancel != null) cancel.then((_) => cancelled = true),
      ]);
      if (cancelled) throw const UpdateCancelled();
    }
    if (downloadProblem != null) throw UpdateException(downloadProblem!);
    onProgress(release.apkSize);
    return File('rutinku-${release.version.name}.apk');
  }

  @override
  Future<void> cleanUp() async => cleanUps++;
}

/// Sisi Android tiruan.
class FakeAppUpdater extends AppUpdater {
  FakeAppUpdater({this.installed = '1.3.1+16'});

  String installed;
  bool allowed = true;

  /// Jawaban pengguna di halaman izin Android.
  bool grants = true;
  UpdateProblem? verifyProblem;

  /// Jika terisi, pemeriksaan APK menunggu ini dulu.
  Completer<void>? verifyGate;

  /// Satu entri per dialog pemasangan yang dibuka.
  final List<Completer<InstallResult>> dialogs = [];
  final List<String> installedPaths = [];
  int permissionRequests = 0;

  @override
  bool get isSupported => true;

  @override
  Future<AppVersion> installedVersion() async =>
      AppVersion.tryParse(installed)!;

  @override
  Future<bool> canInstall() async => allowed;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return allowed = grants;
  }

  @override
  Future<void> verify(String path, AppVersion expected) async {
    await verifyGate?.future;
    if (verifyProblem != null) throw UpdateException(verifyProblem!);
  }

  @override
  Future<InstallResult> install(String path) {
    installedPaths.add(path);
    dialogs.add(Completer<InstallResult>());
    return dialogs.last.future;
  }
}
