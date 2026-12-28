import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_release.dart';
import '../models/app_version.dart';
import '../models/update_problem.dart';
import '../services/app_logger.dart';

/// Akses data untuk update aplikasi: daftar rilis GitHub, berkas APK di
/// folder cache, dan catatan pengecekan di SharedPreferences.
///
/// Repo rilisnya publik, jadi tidak ada token di aplikasi. Kegagalan dilempar
/// sebagai [UpdateException]; penyebab aslinya masuk log.
class UpdateRepository {
  UpdateRepository({
    http.Client? client,
    Future<Directory> Function()? cacheDirectory,
    this.requestTimeout = const Duration(seconds: 15),
    this.stallTimeout = const Duration(seconds: 30),
  })  : _injectedClient = client,
        _cacheDirectory = cacheDirectory ?? getTemporaryDirectory;

  static final _log = AppLogger.get('update');

  static const checkedAtKey = 'rutinku_update_checked_at';
  static const releaseKey = 'rutinku_update_release';
  static const snoozedVersionKey = 'rutinku_update_snoozed_version';
  static const snoozedUntilKey = 'rutinku_update_snoozed_until';

  static final releasesUrl = Uri.https(
    'api.github.com',
    '/repos/${AppRelease.repository}/releases',
    {'per_page': '20'},
  );

  static const _headers = {'User-Agent': 'RutinKu'};
  static const _redirects = {301, 302, 303, 307, 308};

  final http.Client? _injectedClient;
  final Future<Directory> Function() _cacheDirectory;

  /// Batas menunggu balasan pertama server.
  final Duration requestTimeout;

  /// Unduhan dianggap putus jika selama ini tidak ada data yang masuk.
  final Duration stallTimeout;

  late final http.Client _client = _injectedClient ?? http.Client();

  // ---------------------------------------------------------------- GitHub

  /// Rilis stabil dengan versi tertinggi, atau `null` jika belum ada.
  ///
  /// Dipilih dari nomor versi, bukan urutan terbit, supaya perbaikan untuk
  /// versi lama yang terbit belakangan tidak dianggap yang terbaru.
  Future<AppRelease?> fetchLatestStable() async {
    try {
      final response = await _client.get(releasesUrl, headers: {
        ..._headers,
        'Accept': 'application/vnd.github+json',
      }).timeout(requestTimeout);
      if (response.statusCode != 200) {
        // 403/429 = batas 60 permintaan per jam per alamat IP.
        _log.warning('Cek update: GitHub membalas ${response.statusCode}');
        throw const UpdateException(UpdateProblem.server);
      }
      AppRelease? latest;
      final json = jsonDecode(utf8.decode(response.bodyBytes)) as List;
      for (final item in json.whereType<Map<String, dynamic>>()) {
        final release = AppRelease.fromGitHub(item);
        if (release == null) continue;
        if (latest == null || release.version.isNewerThan(latest.version)) {
          latest = release;
        }
      }
      return latest;
    } on UpdateException {
      rethrow;
    } catch (e, s) {
      _log.warning('Cek update gagal', e, s);
      throw UpdateException(
        _isNetworkError(e) ? UpdateProblem.offline : UpdateProblem.server,
      );
    }
  }

  // ---------------------------------------------------------------- Unduhan

  /// Mengunduh APK [release] ke cache dan memeriksa ukuran serta sidik jari
  /// SHA-256-nya. Berkas yang sudah lengkap dari percobaan sebelumnya dipakai
  /// lagi. Selesainya [cancel] menghentikan unduhan ([UpdateCancelled]).
  Future<File> download(
    AppRelease release, {
    required void Function(int received) onProgress,
    Future<void>? cancel,
  }) async {
    var cancelled = false;
    unawaited(cancel?.then((_) => cancelled = true));

    File? part;
    RandomAccessFile? output;
    var received = 0;
    try {
      final target = await _apkFile(release);
      if (await target.exists()) {
        onProgress(release.apkSize);
        if (await _isIntact(target, release)) return target;
      }
      await cleanUp();
      await target.parent.create(recursive: true);

      part = File('${target.path}.part');
      final response = await _openDownload(release.apkUrl, cancel);
      output = await part.open(mode: FileMode.write);
      await for (final chunk in response.stream.timeout(stallTimeout)) {
        if (cancelled) throw const UpdateCancelled();
        received += chunk.length;
        if (received > release.apkSize) {
          throw const UpdateException(UpdateProblem.corrupted);
        }
        await output.writeFrom(chunk);
        onProgress(received);
      }
      await output.close();
      output = null;

      if (cancelled) throw const UpdateCancelled();
      if (received < release.apkSize) {
        throw const UpdateException(UpdateProblem.downloadInterrupted);
      }
      if (!await _isIntact(part, release)) {
        _log.warning('Sidik jari APK ${release.version} tidak cocok');
        throw const UpdateException(UpdateProblem.corrupted);
      }
      final apk = await part.rename(target.path);
      _log.info('APK ${release.version} terunduh dan cocok (${release.apkSize} byte)');
      return apk;
    } catch (e, s) {
      await _discard(output, part);
      if (cancelled || e is UpdateCancelled) {
        _log.info('Unduhan ${release.version} dibatalkan pengguna');
        throw const UpdateCancelled();
      }
      _log.warning('Unduhan ${release.version} gagal di byte $received', e, s);
      if (e is UpdateException) rethrow;
      throw UpdateException(switch (e) {
        FileSystemException() => UpdateProblem.storage,
        _ when !_isNetworkError(e) => UpdateProblem.server,
        _ when received > 0 => UpdateProblem.downloadInterrupted,
        _ => UpdateProblem.offline,
      });
    }
  }

  /// GitHub mengalihkan unduhan ke server berkasnya. Setiap alamat diperiksa
  /// sendiri supaya pengalihan tidak bisa keluar dari HTTPS milik GitHub.
  Future<http.StreamedResponse> _openDownload(
    Uri url,
    Future<void>? cancel,
  ) async {
    for (var hop = 0; hop < 5; hop++) {
      if (!_isGitHubHost(url)) {
        _log.warning('Unduhan dialihkan ke alamat lain: ${url.host}');
        throw const UpdateException(UpdateProblem.server);
      }
      final request = http.AbortableRequest('GET', url, abortTrigger: cancel)
        ..followRedirects = false
        ..headers.addAll(_headers);
      final response = await _client.send(request).timeout(requestTimeout);
      final location = response.headers['location'];
      if (_redirects.contains(response.statusCode) && location != null) {
        await response.stream.drain<void>();
        url = url.resolve(location);
        continue;
      }
      if (response.statusCode == 200) return response;

      _log.warning('Unduhan ditolak server: ${response.statusCode}');
      throw UpdateException(
        response.statusCode == 404 || response.statusCode == 410
            ? UpdateProblem.notFound
            : UpdateProblem.server,
      );
    }
    throw const UpdateException(UpdateProblem.server);
  }

  static bool _isGitHubHost(Uri url) =>
      url.isScheme('https') &&
      (url.host == 'github.com' ||
          url.host.endsWith('.githubusercontent.com'));

  static bool _isNetworkError(Object e) =>
      e is SocketException ||
      e is TlsException ||
      e is HttpException ||
      e is http.ClientException ||
      e is TimeoutException;

  /// Dihitung dari berkas di penyimpanan, bukan dari data yang lewat, jadi
  /// kerusakan saat menulis juga ketahuan.
  Future<bool> _isIntact(File file, AppRelease release) async {
    if (await file.length() != release.apkSize) return false;
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString() == release.sha256;
  }

  Future<void> _discard(RandomAccessFile? output, File? part) async {
    try {
      await output?.close();
      if (part != null && await part.exists()) await part.delete();
    } catch (e, s) {
      _log.warning('Sisa unduhan gagal dihapus', e, s);
    }
  }

  Future<Directory> _updateDirectory() async =>
      Directory('${(await _cacheDirectory()).path}/update');

  Future<File> _apkFile(AppRelease release) async =>
      File('${(await _updateDirectory()).path}/rutinku-${release.version.name}.apk');

  /// Menghapus APK lama, mis. setelah update terpasang.
  Future<void> cleanUp() async {
    try {
      final directory = await _updateDirectory();
      if (await directory.exists()) await directory.delete(recursive: true);
    } catch (e, s) {
      _log.warning('APK lama gagal dihapus', e, s);
    }
  }

  // ---------------------------------------------------------------- Catatan

  /// Kapan daftar rilis terakhir berhasil dibaca.
  Future<DateTime?> checkedAt() => _read(
        (prefs) => DateTime.tryParse(prefs.getString(checkedAtKey) ?? ''),
      );

  /// Rilis dari pengecekan terakhir, supaya pemberitahuan tetap ada saat
  /// offline dan setelah aplikasi dibuka ulang.
  Future<AppRelease?> savedRelease() => _read((prefs) {
        final json = prefs.getString(releaseKey);
        return json == null
            ? null
            : AppRelease.fromMap(jsonDecode(json) as Map<String, dynamic>);
      });

  Future<void> saveCheck(AppRelease? release, DateTime now) =>
      _write((prefs) async {
        await prefs.setString(checkedAtKey, now.toIso8601String());
        if (release == null) {
          await prefs.remove(releaseKey);
        } else {
          await prefs.setString(releaseKey, jsonEncode(release.toMap()));
        }
      });

  /// Menunda pemberitahuan otomatis untuk [version] sampai [until].
  Future<void> snooze(AppVersion version, DateTime until) =>
      _write((prefs) async {
        await prefs.setString(snoozedVersionKey, version.toString());
        await prefs.setString(snoozedUntilKey, until.toIso8601String());
      });

  Future<bool> isSnoozed(AppVersion version, DateTime now) async =>
      await _read((prefs) {
        final until = DateTime.tryParse(prefs.getString(snoozedUntilKey) ?? '');
        return until != null &&
            now.isBefore(until) &&
            prefs.getString(snoozedVersionKey) == version.toString();
      }) ??
      false;

  /// Catatan yang rusak atau tidak terbaca dianggap tidak ada.
  Future<T?> _read<T>(T? Function(SharedPreferences prefs) read) async {
    try {
      return read(await SharedPreferences.getInstance());
    } catch (e, s) {
      _log.warning('Catatan update gagal dibaca', e, s);
      return null;
    }
  }

  Future<void> _write(Future<void> Function(SharedPreferences) write) async {
    try {
      await write(await SharedPreferences.getInstance());
    } catch (e, s) {
      _log.warning('Catatan update gagal disimpan', e, s);
    }
  }
}
