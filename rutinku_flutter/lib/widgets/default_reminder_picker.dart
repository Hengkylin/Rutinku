import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifiers/default_reminder_notifier.dart';
import 'reminder_time_field.dart';

/// Pilihan jam pengingat untuk rutinitas baru. Dipakai panduan awal dan
/// halaman Pengingat; langsung berlaku.
class DefaultReminderPicker extends ConsumerWidget {
  const DefaultReminderPicker({super.key});

  static const _presets = {
    'Pagi 07:00': '07:00',
    'Siang 12:00': '12:00',
    'Malam 19:00': '19:00',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(defaultReminderProvider);
    final isCustom = selected != null && !_presets.containsValue(selected);
    void select(String? time) =>
        ref.read(defaultReminderProvider.notifier).select(time);

    Future<void> pickOther() async {
      final picked = await showTimePicker(
        context: context,
        initialTime: ReminderTimeField.parse(selected) ??
            const TimeOfDay(hour: 6, minute: 0),
        helpText: 'Pilih jam pengingat',
      );
      if (picked != null) select(ReminderTimeField.format(picked));
    }

    Widget chip(String id, String label, bool isSelected, VoidCallback onTap) =>
        ChoiceChip(
          key: Key('default_reminder_$id'),
          label: Text(label),
          selected: isSelected,
          showCheckmark: false,
          onSelected: (_) => onTap(),
        );

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        chip('none', 'Tanpa', selected == null, () => select(null)),
        for (final MapEntry(key: label, value: time) in _presets.entries)
          chip(time, label, selected == time, () => select(time)),
        chip(
          'other',
          isCustom ? 'Pukul $selected' : 'Jam lain',
          isCustom,
          pickOther,
        ),
      ],
    );
  }
}
