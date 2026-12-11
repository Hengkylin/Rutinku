import 'package:flutter/material.dart';

/// Helper tunggal untuk menampilkan SnackBar bergaya seragam di seluruh
/// aplikasi (merah untuk error, hijau untuk sukses).
///
/// SnackBar yang sedang tampil disembunyikan dulu, sehingga umpan balik aksi
/// terbaru langsung terlihat (tidak mengantre di belakang pesan lama).
void showAppSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
  Duration duration = const Duration(seconds: 4),
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor:
          isError ? Colors.red.shade600 : const Color(0xFF16A34A),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(16),
      duration: duration,
    ),
  );
}

/// Pesan error untuk pengguna: tanpa awalan teknis "Exception: ".
String errorText(Object error) =>
    error.toString().replaceFirst('Exception: ', '');
