/// Nomor versi aplikasi, dari `pubspec.yaml` ("1.3.1+16") atau tag rilis
/// GitHub ("v1.4.0", "v1.4.0-rc.1").
class AppVersion {
  const AppVersion(
    this.major,
    this.minor,
    this.patch, {
    this.preRelease,
    this.build,
  });

  final int major;
  final int minor;
  final int patch;

  /// Bagian setelah "-", mis. "rc.1". `null` = versi stabil.
  final String? preRelease;

  /// Bagian setelah "+". Tag rilis biasanya tidak menyebutkannya.
  final int? build;

  static final _pattern = RegExp(
    r'^v?(\d{1,9})\.(\d{1,9})\.(\d{1,9})'
    r'(?:-([0-9A-Za-z.-]+))?(?:\+(\d{1,9}))?$',
  );

  /// `null` jika [text] bukan nomor versi (mis. tag "dev-latest").
  static AppVersion? tryParse(String? text) {
    final match = _pattern.firstMatch(text?.trim() ?? '');
    if (match == null) return null;
    return AppVersion(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
      preRelease: match[4],
      build: match[5] == null ? null : int.parse(match[5]!),
    );
  }

  bool get isStable => preRelease == null;

  /// Tanpa nomor build: "1.4.0" atau "1.4.0-rc.1".
  String get name =>
      '$major.$minor.$patch${preRelease == null ? '' : '-$preRelease'}';

  /// Nomor build hanya dibandingkan jika kedua sisi menyebutkannya. Dengan
  /// begitu 1.3.1+16 (build penguji) tidak ditawari tag v1.3.1.
  bool isNewerThan(AppVersion other) {
    for (final (mine, theirs) in [
      (major, other.major),
      (minor, other.minor),
      (patch, other.patch),
    ]) {
      if (mine != theirs) return mine > theirs;
    }
    final pre = _comparePreRelease(preRelease, other.preRelease);
    if (pre != 0) return pre > 0;
    return build != null && other.build != null && build! > other.build!;
  }

  /// Aturan SemVer: versi stabil di atas pra-rilisnya, bagian angka
  /// dibandingkan sebagai angka (rc.10 di atas rc.2).
  static int _comparePreRelease(String? a, String? b) {
    if (a == b) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    final left = a.split('.');
    final right = b.split('.');
    for (var i = 0; i < left.length && i < right.length; i++) {
      final x = int.tryParse(left[i]);
      final y = int.tryParse(right[i]);
      final order = switch ((x, y)) {
        (final int x, final int y) => x.compareTo(y),
        (int _, null) => -1,
        (null, int _) => 1,
        _ => left[i].compareTo(right[i]),
      };
      if (order != 0) return order;
    }
    return left.length.compareTo(right.length);
  }

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      other.name == name &&
      other.build == build;

  @override
  int get hashCode => Object.hash(name, build);

  @override
  String toString() => build == null ? name : '$name+$build';
}
