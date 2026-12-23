import 'package:flutter/material.dart';

/// Satu-satunya cara membuka sheet rutinitas (Tambah, Edit, Refleksi). Sheet
/// bisa setinggi layar dan terdorong ke atas oleh keyboard (`viewInsets`),
/// sehingga kolom yang diisi tetap terlihat. Warna dan sudutnya dari tema.
Future<T?> showHabitFormSheet<T>(BuildContext context, Widget sheet) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: sheet,
    ),
  );
}
