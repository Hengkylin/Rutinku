import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// Bagian tampilan yang dipakai bersama oleh form Tambah & Edit Rutinitas
/// (P9: sebelumnya ditulis ulang di kedua bottom sheet).

/// Kolom input form rutinitas; warnanya dari `AppTheme`.
InputDecoration habitInputDecoration({String? hintText}) =>
    InputDecoration(hintText: hintText);

/// Label di atas setiap kolom form rutinitas.
class HabitFieldLabel extends StatelessWidget {
  const HabitFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.titleSmall);
}

/// Kepala bottom sheet: garis pegangan, judul, dan keterangan.
class HabitSheetHeader extends StatelessWidget {
  const HabitSheetHeader({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppPalette.of(context).control,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Semantics(header: true, child: Text(title, style: text.headlineSmall)),
        const SizedBox(height: 6),
        Text(subtitle, style: text.bodySmall),
      ],
    );
  }
}
