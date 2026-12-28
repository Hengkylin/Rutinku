import 'package:flutter/material.dart';

/// Palet RutinKu, diambil dari logonya: ungu kepala kalender, toska centang,
/// navy tulisan "RutinKu", dan putih keunguan latarnya. Satu-satunya tempat
/// kode warna di aplikasi; dijaga oleh `test/refactor_guard_test.dart`.
///
/// Aturan pakai (alasan lengkap di `DESIGN.md`):
/// - [done] hanya untuk hal yang SUDAH SELESAI. Tombol, tautan, dan judul
///   tidak memakainya, supaya sekali lihat langsung terbaca mana yang beres.
/// - [danger] dan [warning] hanya untuk status, tidak pernah untuk hiasan.
/// - Kontras tiap pasangan teks dihitung di `test/theme_contrast_test.dart`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.sunken,
    required this.outline,
    required this.control,
    required this.ink,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.done,
    required this.onDone,
    required this.success,
    required this.danger,
    required this.dangerSoft,
    required this.dangerFill,
    required this.onDangerFill,
    required this.warning,
    required this.warningSoft,
    required this.snack,
    required this.onSnack,
    required this.snackAction,
    required this.blockPartial,
    required this.blockEmpty,
    required this.blockSlab,
    required this.blockEdge,
    required this.shadow,
    required this.brand,
    required this.onBrand,
    required this.brandRing,
    required this.brandHole,
  });

  /// Latar halaman.
  final Color background;

  /// Kartu, sheet, dialog, bar navigasi.
  final Color surface;

  /// Isian yang "masuk ke dalam": kolom input, jalur grafik, chip.
  final Color sunken;

  /// Garis pemisah dekoratif.
  final Color outline;

  /// Batas dan ikon kontrol (kontras >= 3:1).
  final Color control;

  /// Teks utama.
  final Color ink;

  /// Teks pendukung (kontras >= 4.5:1).
  final Color muted;

  /// Isi tombol utama dan penanda tab aktif.
  final Color primary;
  final Color onPrimary;

  /// Aksen: selesai (toska, warna centang di logo).
  final Color done;
  final Color onDone;

  /// Teks/ikon bernada selesai di atas [surface].
  final Color success;

  final Color danger;
  final Color dangerSoft;
  final Color dangerFill;
  final Color onDangerFill;

  final Color warning;
  final Color warningSoft;

  final Color snack;
  final Color onSnack;
  final Color snackAction;

  /// Balok hari yang selesai sebagian.
  final Color blockPartial;

  /// Ubin hari tanpa check-in.
  final Color blockEmpty;

  /// Papan tempat balok berdiri.
  final Color blockSlab;

  /// Garis tepi balok penuh, agar toska tetap terbaca di papan terang.
  final Color blockEdge;

  final Color shadow;

  /// Kepala lembar kalender beserta cincin dan lubangnya, seperti di logo.
  final Color brand;
  final Color onBrand;
  final Color brandRing;
  final Color brandHole;

  static const light = AppPalette(
    background: Color(0xFFF5F4FC),
    surface: Color(0xFFFFFFFF),
    sunken: Color(0xFFE4E6FA),
    outline: Color(0xFFD5D5EE),
    control: Color(0xFF7474A6),
    ink: Color(0xFF21327B),
    muted: Color(0xFF565C8A),
    primary: Color(0xFF594BD4),
    onPrimary: Color(0xFFFFFFFF),
    done: Color(0xFF3CC7AA),
    onDone: Color(0xFF14224F),
    success: Color(0xFF0B6E5A),
    danger: Color(0xFFB3261E),
    dangerSoft: Color(0xFFFBE4E4),
    dangerFill: Color(0xFFB3261E),
    onDangerFill: Color(0xFFFFFFFF),
    warning: Color(0xFF8A5200),
    warningSoft: Color(0xFFFFEBC6),
    snack: Color(0xFF21327B),
    onSnack: Color(0xFFFFFFFF),
    snackAction: Color(0xFF6FE3CB),
    blockPartial: Color(0xFF6E79DB),
    blockEmpty: Color(0xFFD3D6F4),
    blockSlab: Color(0xFFECEDFC),
    blockEdge: Color(0xFF14806B),
    shadow: Color(0xFF2A2466),
    brand: Color(0xFF594BD4),
    onBrand: Color(0xFFFFFFFF),
    brandRing: Color(0xFF9A8DFA),
    brandHole: Color(0xFF3B2FA3),
  );

  static const dark = AppPalette(
    background: Color(0xFF11132E),
    surface: Color(0xFF1B1F47),
    sunken: Color(0xFF272C60),
    outline: Color(0xFF373D7A),
    control: Color(0xFF8389C4),
    ink: Color(0xFFF1F1FD),
    muted: Color(0xFFB4B8DE),
    primary: Color(0xFFB0A6FF),
    onPrimary: Color(0xFF17153F),
    done: Color(0xFF3CC7AA),
    onDone: Color(0xFF0A2235),
    success: Color(0xFF5EDBC0),
    danger: Color(0xFFFF9C90),
    dangerSoft: Color(0xFF4A2138),
    dangerFill: Color(0xFFC0392F),
    onDangerFill: Color(0xFFFFFFFF),
    warning: Color(0xFFFFC25C),
    warningSoft: Color(0xFF45351C),
    snack: Color(0xFFE7E6FB),
    onSnack: Color(0xFF17153F),
    snackAction: Color(0xFF0B6E5A),
    blockPartial: Color(0xFF8C96F2),
    blockEmpty: Color(0xFF3B4180),
    blockSlab: Color(0xFF232857),
    blockEdge: Color(0xFF8BF0DA),
    shadow: Color(0xFF000000),
    brand: Color(0xFF594BD4),
    onBrand: Color(0xFFFFFFFF),
    brandRing: Color(0xFF9A8DFA),
    brandHole: Color(0xFF3B2FA3),
  );

  static AppPalette forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  /// Palet tema aktif. Tanpa `AppTheme` (mis. `MaterialApp` polos di tes)
  /// palet dipilih dari kecerahan tema.
  static AppPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppPalette>() ?? forBrightness(theme.brightness);
  }

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      sunken: mix(sunken, other.sunken),
      outline: mix(outline, other.outline),
      control: mix(control, other.control),
      ink: mix(ink, other.ink),
      muted: mix(muted, other.muted),
      primary: mix(primary, other.primary),
      onPrimary: mix(onPrimary, other.onPrimary),
      done: mix(done, other.done),
      onDone: mix(onDone, other.onDone),
      success: mix(success, other.success),
      danger: mix(danger, other.danger),
      dangerSoft: mix(dangerSoft, other.dangerSoft),
      dangerFill: mix(dangerFill, other.dangerFill),
      onDangerFill: mix(onDangerFill, other.onDangerFill),
      warning: mix(warning, other.warning),
      warningSoft: mix(warningSoft, other.warningSoft),
      snack: mix(snack, other.snack),
      onSnack: mix(onSnack, other.onSnack),
      snackAction: mix(snackAction, other.snackAction),
      blockPartial: mix(blockPartial, other.blockPartial),
      blockEmpty: mix(blockEmpty, other.blockEmpty),
      blockSlab: mix(blockSlab, other.blockSlab),
      blockEdge: mix(blockEdge, other.blockEdge),
      shadow: mix(shadow, other.shadow),
      brand: mix(brand, other.brand),
      onBrand: mix(onBrand, other.onBrand),
      brandRing: mix(brandRing, other.brandRing),
      brandHole: mix(brandHole, other.brandHole),
    );
  }
}
