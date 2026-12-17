import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Bagian tampilan yang dipakai bersama oleh form Tambah & Edit Rutinitas
/// (P9: sebelumnya ditulis ulang di kedua bottom sheet).

/// Gaya kolom input form rutinitas.
InputDecoration habitInputDecoration({String? hintText}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: 1.5),
      );

  return InputDecoration(
    hintText: hintText,
    hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    filled: true,
    fillColor: Colors.white,
    enabledBorder: border(Colors.grey.shade200),
    focusedBorder: border(AppColors.navy),
    errorBorder: border(Colors.red),
    focusedErrorBorder: border(Colors.red),
  );
}

/// Judul kecil di atas setiap kolom form rutinitas.
class HabitFieldLabel extends StatelessWidget {
  const HabitFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.slate700,
      ),
    );
  }
}

/// Kepala bottom sheet rutinitas: garis pegangan, label kecil, judul, dan
/// keterangan.
class HabitSheetHeader extends StatelessWidget {
  const HabitSheetHeader({
    super.key,
    required this.overline,
    required this.title,
    required this.subtitle,
  });

  final String overline;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          overline,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
            color: AppColors.slate500,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
        ),
      ],
    );
  }
}
