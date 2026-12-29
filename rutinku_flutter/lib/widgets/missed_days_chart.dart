import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../utils/date_id.dart';

/// Jumlah jadwal terlewat per hari dalam seminggu; hari yang paling sering
/// terlewat berwarna utama. Dipakai Analitik dan contoh di panduan awal.
class MissedDaysChart extends StatelessWidget {
  const MissedDaysChart({
    super.key,
    required this.missed,
    this.barHeight = 84,
    this.growth = 1,
  });

  /// Indeks 0 = Senin. Minimal satu hari harus lebih dari 0.
  final List<int> missed;

  /// Tinggi batang hari yang paling sering terlewat.
  final double barHeight;

  /// 0 = batang belum tumbuh, 1 = lengkap. Senin tumbuh lebih dulu, dan warna
  /// utamanya baru muncul setelah semua batang bisa dibandingkan.
  final double growth;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final most = missed.reduce(math.max);
    final marked = ((growth - 0.8) / 0.2).clamp(0.0, 1.0);
    final heights = [
      for (var i = 0; i < 7; i++)
        math.max(2.0, barHeight * missed[i] / most * _grown(i)),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Semantics(
              label: '${DateId.days[i]} ${missed[i]} kali terlewat',
              excludeSemantics: true,
              child: Column(
                children: [
                  // Tinggi grafik tetap selama batangnya tumbuh.
                  SizedBox(height: barHeight - heights[i]),
                  Text(
                    '${(missed[i] * _grown(i)).round()}',
                    style:
                        missed[i] == most ? text.titleSmall : text.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 24,
                    height: heights[i],
                    decoration: BoxDecoration(
                      color: missed[i] == most
                          ? Color.lerp(p.control, p.primary, marked)
                          : p.control,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                  ),
                  Divider(color: p.outline, height: 1),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(DateId.daysShort[i], style: text.labelMedium),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  double _grown(int i) => Curves.easeOutCubic
      .transform(((growth - i * 0.06) / 0.44).clamp(0.0, 1.0));
}
