import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

export '../utils/error_text.dart';

/// Isi SnackBar bergaya seragam. Dipisah dari [showAppSnackBar] untuk pesan
/// yang muncul setelah layar asalnya tertutup (mis. undo hapus), ketika hanya
/// `ScaffoldMessengerState` yang masih bisa dipakai.
SnackBar buildAppSnackBar(
  AppPalette palette,
  String message, {
  Key? key,
  bool isError = false,
  Duration duration = const Duration(seconds: 4),
  SnackBarAction? action,
}) {
  return SnackBar(
    key: key,
    content: Text(
      message,
      style: TextStyle(
        color: isError ? palette.onDangerFill : palette.onSnack,
        fontSize: 14,
      ),
    ),
    backgroundColor: isError ? palette.dangerFill : palette.snack,
    behavior: SnackBarBehavior.floating,
    margin: const EdgeInsets.all(16),
    duration: duration,
    // Tanpa ini SnackBar beraksi menetap sampai ditutup manual.
    persist: false,
    action: action,
  );
}

/// Helper tunggal untuk menampilkan SnackBar di seluruh aplikasi (merah
/// untuk error, warna gelap netral untuk konfirmasi).
///
/// SnackBar yang sedang tampil disembunyikan dulu, sehingga umpan balik aksi
/// terbaru langsung terlihat (tidak mengantre di belakang pesan lama).
void showAppSnackBar(
  BuildContext context,
  String message, {
  Key? key,
  bool isError = false,
  Duration duration = const Duration(seconds: 4),
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      buildAppSnackBar(
        AppPalette.of(context),
        message,
        key: key,
        isError: isError,
        duration: duration,
      ),
    );
}
