import '../utils/release_notes.dart';
import 'app_version.dart';

/// Satu rilis stabil di GitHub yang APK-nya bisa dipasang dari aplikasi.
class AppRelease {
  const AppRelease({
    required this.version,
    required this.notes,
    required this.apkUrl,
    required this.apkSize,
    required this.sha256,
  });

  /// Satu-satunya repo yang boleh menjadi sumber update.
  static const repository = 'Hengkylin/Rutinku';

  final AppVersion version;

  /// Catatan perubahan sebagai teks biasa; bisa kosong.
  final String notes;

  final Uri apkUrl;

  /// Ukuran APK dalam byte.
  final int apkSize;

  /// Sidik jari berkas dari GitHub (heksadesimal, huruf kecil).
  final String sha256;

  static final _digest = RegExp(r'^sha256:([0-9a-f]{64})$');

  /// Satu entri dari `GET /repos/{repo}/releases`. `null` jika rilis ini tidak
  /// untuk pengguna biasa (draft, pra-rilis, `dev-latest`) atau APK-nya tidak
  /// bisa diperiksa (tanpa sidik jari, atau alamatnya di luar repo).
  static AppRelease? fromGitHub(Map<String, dynamic> json) {
    if (json['draft'] == true || json['prerelease'] == true) return null;
    final version = AppVersion.tryParse(json['tag_name'] as String?);
    if (version == null || !version.isStable) return null;

    final assets = json['assets'];
    if (assets is! List) return null;
    for (final asset in assets.whereType<Map<String, dynamic>>()) {
      final name = asset['name'];
      if (name is! String || !name.toLowerCase().endsWith('.apk')) continue;
      final release = _build(
        version: version,
        notes: releaseNotesText(json['body'] as String? ?? ''),
        url: asset['browser_download_url'],
        size: asset['size'],
        sha256: _digest.firstMatch('${asset['digest']}'.toLowerCase())?[1],
      );
      if (release != null) return release;
    }
    return null;
  }

  Map<String, dynamic> toMap() => {
        'version': version.toString(),
        'notes': notes,
        'url': apkUrl.toString(),
        'size': apkSize,
        'sha256': sha256,
      };

  /// Kebalikan [toMap], dengan pemeriksaan yang sama seperti data GitHub.
  static AppRelease? fromMap(Map<String, dynamic> map) {
    final version = AppVersion.tryParse(map['version'] as String?);
    if (version == null) return null;
    return _build(
      version: version,
      notes: map['notes'] as String? ?? '',
      url: map['url'],
      size: map['size'],
      sha256: map['sha256'] as String?,
    );
  }

  static AppRelease? _build({
    required AppVersion version,
    required String notes,
    required Object? url,
    required Object? size,
    required String? sha256,
  }) {
    final uri = url is String ? Uri.tryParse(url) : null;
    if (uri == null || !isTrustedUrl(uri)) return null;
    if (size is! int || size <= 0 || sha256 == null) return null;
    return AppRelease(
      version: version,
      notes: notes,
      apkUrl: uri,
      apkSize: size,
      sha256: sha256,
    );
  }

  /// Hanya berkas rilis repo ini, lewat HTTPS.
  static bool isTrustedUrl(Uri url) =>
      url.isScheme('https') &&
      url.host == 'github.com' &&
      url.path.startsWith('/$repository/releases/download/');
}
