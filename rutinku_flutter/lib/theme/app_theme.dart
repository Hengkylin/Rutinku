import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_palette.dart';

/// Radius yang dipakai aplikasi. Tiga tingkat: kontrol, wadah, lembar.
abstract final class AppRadius {
  /// Tombol, kolom input, chip.
  static const double control = 12;

  /// Kartu dan dialog.
  static const double card = 18;

  /// Sudut atas bottom sheet.
  static const double sheet = 26;
}

/// Tema terang dan gelap RutinKu, dibangun dari [AppPalette].
abstract final class AppTheme {
  /// Huruf judul dan angka besar: sempit dan tebal seperti angka di kalender
  /// sobek dinding. Teks isi tetap memakai huruf sistem (Roboto di Android).
  static const displayFont = 'RobotoCondensed';

  static ThemeData light() => _build(AppPalette.light, Brightness.light);

  static ThemeData dark() => _build(AppPalette.dark, Brightness.dark);

  /// Ikon status bar mengikuti tema: gelap di latar terang, terang di latar
  /// gelap. Latarnya transparan karena semua layar memakai warna halaman.
  static SystemUiOverlayStyle statusBarStyle(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final palette = AppPalette.forBrightness(brightness);
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: palette.surface,
      systemNavigationBarIconBrightness:
          dark ? Brightness.light : Brightness.dark,
    );
  }

  static ThemeData _build(AppPalette p, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      primaryContainer: p.sunken,
      onPrimaryContainer: p.ink,
      secondary: p.primary,
      onSecondary: p.onPrimary,
      secondaryContainer: p.sunken,
      onSecondaryContainer: p.ink,
      tertiary: p.lime,
      onTertiary: p.onLime,
      error: p.danger,
      onError: p.surface,
      errorContainer: p.dangerSoft,
      onErrorContainer: p.danger,
      surface: p.surface,
      onSurface: p.ink,
      onSurfaceVariant: p.muted,
      surfaceContainerLowest: p.surface,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surface,
      surfaceContainerHighest: p.sunken,
      surfaceTint: Colors.transparent,
      outline: p.control,
      outlineVariant: p.outline,
      shadow: p.shadow,
      inverseSurface: p.snack,
      onInverseSurface: p.onSnack,
      inversePrimary: p.snackAction,
    );
    // Digabung dengan tipografi platform agar setiap gaya membawa nama
    // fontnya. Gaya tombol dan chip dipakai apa adanya oleh Material, tanpa
    // mewarisi font dari teks di sekitarnya.
    final text = Typography.material2021().black.merge(_textTheme(p));

    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
    );

    // Cincin fokus: garis tegas, bukan hanya perubahan tipis pada isi tombol,
    // supaya terlihat saat memakai keyboard atau switch access.
    WidgetStateProperty<BorderSide?> focusRing([BorderSide? normal]) =>
        WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return BorderSide(color: p.control, width: 3);
          }
          return normal;
        });

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      extensions: [p],
      scaffoldBackgroundColor: p.background,
      canvasColor: p.surface,
      dividerColor: p.outline,
      focusColor: p.control.withValues(alpha: 0.45),
      textTheme: text,
      iconTheme: IconThemeData(color: p.ink),
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: statusBarStyle(brightness),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: p.primary,
        indicatorShape: controlShape,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? p.onPrimary
                : p.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelSmall!.copyWith(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected) ? p.ink : p.muted,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.surface,
        elevation: 0,
        indicatorColor: p.primary,
        indicatorShape: controlShape,
        selectedIconTheme: IconThemeData(color: p.onPrimary, size: 24),
        unselectedIconTheme: IconThemeData(color: p.muted, size: 24),
        selectedLabelTextStyle: text.labelSmall!.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: p.ink,
        ),
        unselectedLabelTextStyle: text.labelSmall!.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: p.muted,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        elevation: 3,
        focusElevation: 3,
        hoverElevation: 4,
        highlightElevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          disabledBackgroundColor: p.sunken,
          disabledForegroundColor: p.muted,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: text.labelLarge,
          shape: controlShape,
        ).copyWith(side: focusRing()),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          disabledBackgroundColor: p.sunken,
          disabledForegroundColor: p.muted,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: text.labelLarge,
          shape: controlShape,
        ).copyWith(side: focusRing()),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.ink,
          disabledForegroundColor: p.muted,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: text.labelLarge,
          shape: controlShape,
        ).copyWith(side: focusRing(BorderSide(color: p.control))),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.ink,
          disabledForegroundColor: p.muted,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          textStyle: text.labelLarge,
          shape: controlShape,
        ).copyWith(side: focusRing()),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: p.ink,
          minimumSize: const Size(48, 48),
        ).copyWith(side: focusRing()),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        hintStyle: TextStyle(color: p.muted, fontSize: 15),
        labelStyle: TextStyle(color: p.muted),
        floatingLabelStyle: TextStyle(
          color: p.ink,
          fontWeight: FontWeight.w600,
        ),
        helperStyle: TextStyle(color: p.muted, fontSize: 12),
        helperMaxLines: 3,
        errorStyle: TextStyle(color: p.danger, fontSize: 12.5),
        errorMaxLines: 3,
        prefixIconColor: p.muted,
        suffixIconColor: p.muted,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        border: inputBorder(p.control),
        enabledBorder: inputBorder(p.control),
        disabledBorder: inputBorder(p.outline),
        focusedBorder: inputBorder(p.primary, 2),
        errorBorder: inputBorder(p.danger),
        focusedErrorBorder: inputBorder(p.danger, 2),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surface,
        selectedColor: p.primary,
        disabledColor: p.sunken,
        side: BorderSide(color: p.control),
        labelStyle: text.labelLarge!.copyWith(
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? p.onPrimary
                : p.ink,
          ),
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        shape: controlShape,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          shape: WidgetStatePropertyAll(controlShape),
          side: WidgetStatePropertyAll(BorderSide(color: p.control)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.primary : p.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.onPrimary : p.ink,
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.onPrimary : p.ink,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.onPrimary : p.control,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.primary : p.surface,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.primary : p.control,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: p.outline),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.ink,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodySmall,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        modalBackgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: p.control,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.snack,
        contentTextStyle:
            text.bodyMedium!.copyWith(color: p.onSnack, fontSize: 14),
        actionTextColor: p.snackAction,
        behavior: SnackBarBehavior.floating,
        shape: controlShape,
      ),
      dividerTheme: DividerThemeData(color: p.outline, thickness: 1, space: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.primary,
        linearTrackColor: p.sunken,
      ),
      dropdownMenuTheme: DropdownMenuThemeData(textStyle: text.bodyLarge),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.snack,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: text.bodySmall!.copyWith(color: p.onSnack, fontSize: 13),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: p.surface,
        hourMinuteColor: p.sunken,
        hourMinuteTextColor: p.ink,
        dialBackgroundColor: p.sunken,
        dialHandColor: p.primary,
        dialTextColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.onPrimary : p.ink,
        ),
        entryModeIconColor: p.muted,
        helpTextStyle: text.bodyMedium,
      ),
    );
  }

  static TextTheme _textTheme(AppPalette p) {
    TextStyle display(double size, {double height = 1.05}) => TextStyle(
          fontFamily: displayFont,
          fontWeight: FontWeight.w700,
          fontSize: size,
          height: height,
          color: p.ink,
        );
    TextStyle body(
      double size, {
      FontWeight weight = FontWeight.w400,
      Color? color,
      double height = 1.4,
    }) =>
        TextStyle(
          fontWeight: weight,
          fontSize: size,
          height: height,
          color: color ?? p.ink,
          letterSpacing: 0,
        );

    return TextTheme(
      displayLarge: display(64, height: 0.95),
      displayMedium: display(48, height: 1),
      displaySmall: display(38, height: 1),
      headlineLarge: display(34),
      headlineMedium: display(30),
      headlineSmall: display(26, height: 1.12),
      titleLarge: display(22, height: 1.15),
      titleMedium: body(16, weight: FontWeight.w600, height: 1.3),
      titleSmall: body(14, weight: FontWeight.w600, height: 1.3),
      bodyLarge: body(16),
      bodyMedium: body(14.5),
      bodySmall: body(13, color: p.muted, height: 1.35),
      labelLarge: body(15, weight: FontWeight.w700, height: 1.2),
      labelMedium: body(13, weight: FontWeight.w600, height: 1.2),
      labelSmall: body(12, weight: FontWeight.w600, height: 1.2),
    );
  }
}
