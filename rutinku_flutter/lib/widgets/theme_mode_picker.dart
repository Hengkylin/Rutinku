import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifiers/theme_mode_notifier.dart';

/// Pilihan tema: ikut sistem, terang, atau gelap. Langsung berlaku. Dipakai
/// panduan awal dan Milikku.
class ThemeModePicker extends ConsumerWidget {
  const ThemeModePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SegmentedButton<ThemeMode>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: ThemeMode.system,
          icon: Icon(Icons.smartphone_outlined, size: 18),
          label: Text('Sistem'),
        ),
        ButtonSegment(
          value: ThemeMode.light,
          icon: Icon(Icons.light_mode_outlined, size: 18),
          label: Text('Terang'),
        ),
        ButtonSegment(
          value: ThemeMode.dark,
          icon: Icon(Icons.dark_mode_outlined, size: 18),
          label: Text('Gelap'),
        ),
      ],
      selected: {ref.watch(themeModeProvider)},
      onSelectionChanged: (selection) =>
          ref.read(themeModeProvider.notifier).select(selection.single),
    );
  }
}
