import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/validators.dart';
import 'habit_form_parts.dart';

/// Input "Target Harian" (angka, default 1) dan "Satuan" (opsional) untuk
/// Progressive Habit. Dipakai bersama oleh form tambah & edit kebiasaan.
/// Aturan input ada di [Validators]; gaya field mengikuti form induk lewat
/// [decoration].
class HabitTargetFields extends StatelessWidget {
  const HabitTargetFields({
    super.key,
    required this.targetController,
    required this.unitController,
    required this.decoration,
    this.enabled = true,
  });

  final TextEditingController targetController;
  final TextEditingController unitController;
  final InputDecoration Function({String? hintText}) decoration;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: _buildField(
                label: 'Target harian',
                child: TextFormField(
                  key: const Key('habit_target_field'),
                  controller: targetController,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: decoration(hintText: '8'),
                  validator: Validators.validateTargetValue,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: _buildField(
                label: 'Satuan (opsional)',
                child: TextFormField(
                  key: const Key('habit_unit_field'),
                  controller: unitController,
                  enabled: enabled,
                  decoration: decoration(hintText: 'gelas, menit'),
                  validator: Validators.validateUnit,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Menjelaskan kapan kartu memakai tombol [+] agar jumlah tidak
        // tertukar diisi di kolom Satuan.
        Text(
          'Target 1 cukup dicentang sekali. Target di atas 1 dicatat bertahap '
          'dengan tombol [+], misalnya 8 gelas.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _buildField({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HabitFieldLabel(label),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}
