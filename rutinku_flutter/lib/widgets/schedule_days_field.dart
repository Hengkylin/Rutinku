import 'package:flutter/material.dart';

import '../models/habit_model.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../utils/date_id.dart';

/// Pilihan hari jadwal rutinitas (Sen..Min), dipakai bersama oleh form
/// tambah dan edit rutinitas.
///
/// Nilai = daftar hari terpilih memakai `DateTime.weekday` (1 = Senin ...
/// 7 = Minggu). Ketujuh hari terpilih berarti "setiap hari"; `HabitModel`
/// menyimpannya sebagai list kosong. Minimal satu hari wajib dipilih.
class ScheduleDaysField extends StatelessWidget {
  const ScheduleDaysField({
    super.key,
    required this.initialDays,
    required this.onChanged,
    this.enabled = true,
  });

  /// Hari yang terpilih di awal (semua 7 hari = setiap hari).
  final List<int> initialDays;
  final ValueChanged<List<int>> onChanged;
  final bool enabled;

  static const List<int> allDays = [1, 2, 3, 4, 5, 6, 7];
  static const List<int> weekdays = [1, 2, 3, 4, 5];
  static const List<int> weekend = [6, 7];

  /// Hari terpilih awal untuk sebuah rutinitas (harian -> semua hari).
  static List<int> initialFor(HabitModel habit) =>
      habit.isDaily ? List.of(allDays) : List.of(habit.scheduledDays);

  static String? validate(List<int>? days) =>
      (days == null || days.isEmpty) ? 'Pilih minimal 1 hari' : null;

  /// Ringkasan pilihan, mis. "Setiap hari" atau "Sen, Rab, Jum".
  static String summary(List<int> days) {
    final normalized = HabitModel.normalizeScheduledDays(days);
    if (days.isEmpty) return '';
    if (normalized.isEmpty) return 'Setiap hari';
    return normalized.map((d) => HabitModel.dayShortNames[d - 1]).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return FormField<List<int>>(
      key: const Key('schedule_days_field'),
      initialValue: initialDays,
      validator: validate,
      builder: (state) {
        final selected = state.value ?? const <int>[];
        void setDays(Iterable<int> days) {
          final sorted = days.toSet().toList()..sort();
          state.didChange(sorted);
          onChanged(sorted);
        }

        Widget preset(String key, String label, List<int> days) {
          final active = selected.length == days.length &&
              days.every(selected.contains);
          return ChoiceChip(
            key: Key(key),
            label: Text(label),
            selected: active,
            showCheckmark: false,
            onSelected: enabled ? (_) => setDays(days) : null,
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                // Tujuh hari sebaris bila tiap tombol masih nyaman disentuh;
                // di layar sempit turun menjadi dua baris.
                const gap = 4.0;
                final fit = (constraints.maxWidth - 6 * gap) / 7;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (var day = 1; day <= 7; day++)
                      _DayToggle(
                        key: Key('schedule_day_$day'),
                        day: day,
                        width: fit >= 42 ? fit : 56,
                        selected: selected.contains(day),
                        onChanged: enabled
                            ? (on) => setDays(on
                                ? [...selected, day]
                                : selected.where((d) => d != day))
                            : null,
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              children: [
                preset('schedule_preset_daily', 'Setiap hari', allDays),
                preset('schedule_preset_weekdays', 'Hari kerja', weekdays),
                preset('schedule_preset_weekend', 'Akhir pekan', weekend),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              state.hasError ? state.errorText! : summary(selected),
              key: const Key('schedule_days_summary'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: state.hasError
                        ? AppPalette.of(context).danger
                        : AppPalette.of(context).muted,
                  ),
            ),
          ],
        );
      },
    );
  }
}

class _DayToggle extends StatelessWidget {
  const _DayToggle({
    super.key,
    required this.day,
    required this.width,
    required this.selected,
    required this.onChanged,
  });

  final int day;
  final double width;
  final bool selected;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: DateId.days[day - 1],
      excludeSemantics: true,
      onTap: onChanged == null ? null : () => onChanged!(!selected),
      child: Material(
        color: selected ? p.primary : p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(color: selected ? p.primary : p.control),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onChanged == null ? null : () => onChanged!(!selected),
          child: SizedBox(
            width: width,
            height: 48,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  HabitModel.dayShortNames[day - 1],
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: selected ? p.onPrimary : p.ink,
                      ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
