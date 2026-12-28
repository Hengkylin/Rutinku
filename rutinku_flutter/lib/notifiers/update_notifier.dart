import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_release.dart';
import '../models/app_version.dart';
import '../models/update_problem.dart';
import '../repositories/update_repository.dart';
import '../services/app_logger.dart';
import '../services/app_updater.dart';
import 'today_notifier.dart';

final updateRepositoryProvider =
    Provider<UpdateRepository>((ref) => UpdateRepository());

final appUpdaterProvider = Provider<AppUpdater>((ref) => AppUpdater());

/// Tidak autoDispose: unduhan tetap berjalan saat lembar update ditutup.
final updateProvider =
    NotifierProvider<UpdateNotifier, UpdateState>(UpdateNotifier.new);

enum UpdatePhase {
  /// Belum pernah dicek sejak aplikasi dibuka.
  idle,
  checking,
  upToDate,
  available,

  /// Pengguna perlu mengizinkan RutinKu memasang aplikasi.
  needsPermission,
  downloading,

  /// Menunggu jawaban di dialog pemasangan Android.
  installing,
  failed,
}

@immutable
class UpdateState {
  const UpdateState({
    this.phase = UpdatePhase.idle,
    this.installed,
    this.release,
    this.received = 0,
    this.problem,
  });

  final UpdatePhase phase;

  /// Versi yang terpasang; `null` jika belum diketahui.
  final AppVersion? installed;

  /// Rilis yang lebih baru dari [installed]; `null` jika tidak ada.
  final AppRelease? release;

  /// Byte yang sudah terunduh.
  final int received;

  /// Hanya terisi saat [phase] = [UpdatePhase.failed].
  final UpdateProblem? problem;

  /// 0 sampai 1.
  double get progress =>
      release == null ? 0 : (received / release!.apkSize).clamp(0, 1);

  int get percent => (progress * 100).floor();

  UpdateState _to(UpdatePhase phase, {int received = 0, UpdateProblem? problem}) =>
      UpdateState(
        phase: phase,
        installed: installed,
        release: release,
        received: received,
        problem: problem,
      );
}

/// Alur update: cek rilis → minta izin → unduh → periksa APK → dialog
/// pemasangan Android. Semua kegagalan berakhir di [UpdatePhase.failed]
/// dengan [UpdateProblem], tidak pernah dilempar ke UI.
class UpdateNotifier extends Notifier<UpdateState> {
  static final _log = AppLogger.get('update');

  /// Jarak minimal antar pengecekan otomatis.
  static const checkEvery = Duration(hours: 12);

  /// Lama pemberitahuan otomatis ditunda setelah lembarnya ditutup.
  static const snoozeFor = Duration(days: 3);

  late UpdateRepository _repository;
  late AppUpdater _updater;
  late Clock _clock;

  bool _autoChecking = false;
  bool _preparing = false;
  Completer<void>? _cancel;
  int _installAttempt = 0;

  @override
  UpdateState build() {
    _repository = ref.watch(updateRepositoryProvider);
    _updater = ref.watch(appUpdaterProvider);
    _clock = ref.watch(clockProvider);
    return const UpdateState();
  }

  /// Dipanggil saat aplikasi dibuka dan kembali dari latar belakang. Tidak
  /// pernah melempar atau menampilkan kegagalan; tanpa internet, hasil
  /// pengecekan terakhir yang dipakai.
  ///
  /// `true` jika pengguna perlu diberi tahu sekarang.
  Future<bool> checkAutomatically() async {
    if (!_updater.isSupported || _autoChecking || !_mayAutoCheck) return false;
    _autoChecking = true;
    try {
      final installed = await _updater.installedVersion();
      final now = _clock();
      var release = await _repository.savedRelease();
      if (_isDue(await _repository.checkedAt(), now)) {
        try {
          release = await _repository.fetchLatestStable();
          await _repository.saveCheck(release, now);
        } on UpdateException catch (e) {
          _log.info('Cek update otomatis dilewati (${e.problem.name})');
        }
      }
      final snoozed =
          release != null && await _repository.isSnoozed(release.version, now);
      // Pengguna bisa sudah memulai pengecekan atau unduhan sendiri.
      if (!ref.mounted || !_mayAutoCheck) return false;

      _showResult(installed, release);
      return state.phase == UpdatePhase.available && !snoozed;
    } catch (e, s) {
      _log.warning('Cek update otomatis gagal', e, s);
      return false;
    } finally {
      _autoChecking = false;
    }
  }

  bool get _mayAutoCheck => switch (state.phase) {
        UpdatePhase.idle ||
        UpdatePhase.upToDate ||
        UpdatePhase.available =>
          !_preparing,
        _ => false,
      };

  /// Jam HP yang dimundurkan tidak boleh menghentikan pengecekan.
  static bool _isDue(DateTime? checkedAt, DateTime now) =>
      checkedAt == null ||
      checkedAt.isAfter(now) ||
      now.difference(checkedAt) >= checkEvery;

  void _showResult(AppVersion installed, AppRelease? release) {
    final isNewer = release != null && release.version.isNewerThan(installed);
    state = UpdateState(
      phase: isNewer ? UpdatePhase.available : UpdatePhase.upToDate,
      installed: installed,
      release: isNewer ? release : null,
    );
    // APK yang sudah terpasang tidak perlu disimpan lagi.
    if (!isNewer) unawaited(_repository.cleanUp());
  }

  /// Pengecekan atas permintaan pengguna: selalu bertanya ke server.
  Future<void> check() async {
    if (_isBusy) return;
    if (!_updater.isSupported) {
      state = state._to(
        UpdatePhase.failed,
        problem: UpdateProblem.unsupported,
      );
      return;
    }
    state = state._to(UpdatePhase.checking);
    try {
      final installed = await _updater.installedVersion();
      final release = await _repository.fetchLatestStable();
      await _repository.saveCheck(release, _clock());
      if (ref.mounted) _showResult(installed, release);
    } catch (e, s) {
      _fail(e, s);
    }
  }

  bool get _isBusy =>
      _preparing ||
      state.phase == UpdatePhase.checking ||
      state.phase == UpdatePhase.downloading;

  /// Mengunduh lalu memasang [UpdateState.release]. Izin ditanyakan lebih
  /// dulu, supaya kuota tidak terpakai untuk APK yang tidak boleh dipasang.
  /// Dipanggil lagi saat menunggu dialog Android = tampilkan dialognya lagi.
  Future<void> startUpdate() async {
    final release = state.release;
    if (release == null || _isBusy) return;
    _preparing = true;
    try {
      if (!await _updater.canInstall()) {
        state = state._to(UpdatePhase.needsPermission);
        return;
      }
      final apk = await _download(release);
      await _updater.verify(apk.path, release.version);
      // Tombol batal masih terlihat selama berkas diperiksa.
      if (_cancel?.isCompleted ?? false) throw const UpdateCancelled();
      unawaited(_install(apk));
    } on UpdateCancelled {
      state = state._to(UpdatePhase.available);
    } catch (e, s) {
      _fail(e, s);
    } finally {
      _preparing = false;
    }
  }

  Future<File> _download(AppRelease release) {
    final cancel = _cancel = Completer<void>();
    state = state._to(UpdatePhase.downloading);
    return _repository.download(
      release,
      cancel: cancel.future,
      onProgress: (received) {
        final next = state._to(UpdatePhase.downloading, received: received);
        // Cukup digambar ulang saat persennya berubah.
        if (next.percent != state.percent) state = next;
      },
    );
  }

  /// Tidak ditunggu oleh [startUpdate]: dialog Android bisa ditinggal tanpa
  /// kabar, dan tombolnya harus tetap bisa ditekan lagi.
  Future<void> _install(File apk) async {
    final attempt = ++_installAttempt;
    state = state._to(UpdatePhase.installing);
    try {
      final result = await _updater.install(apk.path);
      if (!ref.mounted || attempt != _installAttempt) return;
      final problem = result.problem;
      state = problem == null
          ? UpdateState(
              phase: UpdatePhase.upToDate,
              installed: state.release?.version,
            )
          : state._to(UpdatePhase.failed, problem: problem);
    } catch (e, s) {
      if (attempt == _installAttempt) _fail(e, s);
    }
  }

  void cancelDownload() {
    final cancel = _cancel;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
  }

  /// Membuka halaman izin Android; jika diizinkan, update langsung lanjut.
  Future<void> grantPermission() async {
    try {
      if (await _updater.requestPermission()) {
        await startUpdate();
      } else {
        throw const UpdateException(UpdateProblem.permissionDenied);
      }
    } catch (e, s) {
      _fail(e, s);
    }
  }

  /// Mengulang langkah yang gagal.
  Future<void> retry() => switch (state.problem) {
        _ when state.release == null => check(),
        UpdateProblem.notFound => check(),
        UpdateProblem.permissionDenied => grantPermission(),
        _ => startUpdate(),
      };

  /// Lembar update ditutup. Menutupnya berarti "nanti": pemberitahuan otomatis
  /// untuk versi ini ditunda, tetapi tetap terlihat di Milikku.
  Future<void> sheetClosed() async {
    switch (state.phase) {
      case UpdatePhase.available:
        break;
      case UpdatePhase.needsPermission || UpdatePhase.failed:
        state = state._to(
          state.release == null ? UpdatePhase.idle : UpdatePhase.available,
        );
      default:
        return;
    }
    final release = state.release;
    if (release == null) return;
    await _repository.snooze(release.version, _clock().add(snoozeFor));
  }

  void _fail(Object error, StackTrace stack) {
    if (!ref.mounted) return;
    final problem = switch (error) {
      UpdateException(:final problem) => problem,
      _ => UpdateProblem.unexpected,
    };
    _log.warning('Update gagal (${problem.name})', error, stack);
    state = state._to(UpdatePhase.failed, problem: problem);
  }
}
