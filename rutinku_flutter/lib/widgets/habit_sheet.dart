import 'package:flutter/material.dart';

/// Satu-satunya cara membuka form rutinitas (Tambah / Edit) sebagai bottom
/// sheet (P9: sebelumnya konfigurasi ini disalin di Dashboard, HabitCard, dan
/// halaman Pengingat). Sheet bisa setinggi layar dan terdorong ke atas oleh
/// keyboard (`viewInsets`), sehingga kolom yang diisi tetap terlihat.
Future<T?> showHabitFormSheet<T>(BuildContext context, Widget sheet) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: sheet,
    ),
  );
}
