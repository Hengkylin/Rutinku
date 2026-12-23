import 'package:flutter/material.dart';

/// Pilihan suasana hati pada refleksi.
///
/// [value] tetap berupa emoji karena itulah yang sudah tersimpan di HP dan
/// cadangan cloud pengguna; layar menampilkannya sebagai [icon] + [label].
class Mood {
  const Mood(this.value, this.label, this.icon);

  final String value;
  final String label;
  final IconData icon;

  static const options = [
    Mood('😄', 'Senang', Icons.sentiment_satisfied_alt_outlined),
    Mood('😐', 'Biasa', Icons.sentiment_neutral_outlined),
    Mood('😫', 'Lelah', Icons.sentiment_dissatisfied_outlined),
  ];

  /// `null` jika [value] kosong atau berasal dari versi lama yang tidak ada
  /// di [options].
  static Mood? fromValue(String? value) =>
      options.where((m) => m.value == value).firstOrNull;
}
