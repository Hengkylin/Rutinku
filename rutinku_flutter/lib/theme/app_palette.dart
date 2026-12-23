import 'package:flutter/material.dart';

/// Palet RutinKu untuk tema terang ("kertas hangat + navy") dan gelap
/// ("navy pekat + lime"). Satu-satunya tempat kode warna di aplikasi; dijaga
/// oleh `test/refactor_guard_test.dart`.
///
/// Aturan pakai (alasan lengkap di `DESIGN.md`):
/// - [lime] hanya untuk hal yang SUDAH SELESAI. Tombol, tautan, dan judul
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
    required this.lime,
    required this.onLime,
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

  /// Aksen: selesai.
  final Color lime;
  final Color onLime;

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

  /// Garis tepi balok penuh, agar lime tetap terbaca di papan terang.
  final Color blockEdge;

  final Color shadow;

  static const light = AppPalette(
    background: Color(0xFFF6F2E9),
    surface: Color(0xFFFFFDF8),
    sunken: Color(0xFFEAE4D6),
    outline: Color(0xFFD6CEBC),
    control: Color(0xFF857E6C),
    ink: Color(0xFF17264D),
    muted: Color(0xFF56607A),
    primary: Color(0xFF1F3263),
    onPrimary: Color(0xFFFFFFFF),
    lime: Color(0xFFC4EE4B),
    onLime: Color(0xFF17264D),
    success: Color(0xFF2E6A12),
    danger: Color(0xFFB3261E),
    dangerSoft: Color(0xFFFAE3DE),
    dangerFill: Color(0xFFB3261E),
    onDangerFill: Color(0xFFFFFFFF),
    warning: Color(0xFF7E4E00),
    warningSoft: Color(0xFFF8E8C4),
    snack: Color(0xFF17264D),
    onSnack: Color(0xFFFFFFFF),
    snackAction: Color(0xFFC4EE4B),
    blockPartial: Color(0xFF6E82B4),
    blockEmpty: Color(0xFFDDD5C3),
    blockSlab: Color(0xFFFFFDF8),
    blockEdge: Color(0xFF5B7F12),
    shadow: Color(0xFF3A3320),
  );

  static const dark = AppPalette(
    background: Color(0xFF0D152B),
    surface: Color(0xFF17223F),
    sunken: Color(0xFF223054),
    outline: Color(0xFF2F3E66),
    control: Color(0xFF7C8BB3),
    ink: Color(0xFFEFF2FA),
    muted: Color(0xFFAAB5D0),
    primary: Color(0xFFDDE4F7),
    onPrimary: Color(0xFF131F40),
    lime: Color(0xFFC4EE4B),
    onLime: Color(0xFF131F40),
    success: Color(0xFFB7E24A),
    danger: Color(0xFFFF9C90),
    dangerSoft: Color(0xFF46222B),
    dangerFill: Color(0xFFC0392F),
    onDangerFill: Color(0xFFFFFFFF),
    warning: Color(0xFFF2C063),
    warningSoft: Color(0xFF43351B),
    snack: Color(0xFFE6EBF9),
    onSnack: Color(0xFF131F40),
    snackAction: Color(0xFF2E6A12),
    blockPartial: Color(0xFF8FA3D6),
    blockEmpty: Color(0xFF3A4A78),
    blockSlab: Color(0xFF1C294B),
    blockEdge: Color(0xFFC4EE4B),
    shadow: Color(0xFF000000),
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
      lime: mix(lime, other.lime),
      onLime: mix(onLime, other.onLime),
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
    );
  }
}
