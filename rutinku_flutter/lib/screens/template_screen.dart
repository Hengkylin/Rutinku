import 'package:flutter/material.dart';

import '../utils/habit_icon.dart';
import '../widgets/page_parts.dart';

/// Contoh rutinitas untuk memulai. Mengembalikan `{title, category}` dari
/// templat yang dipilih, atau `'custom'` untuk form kosong.
class TemplateScreen extends StatelessWidget {
  const TemplateScreen({super.key});

  static const Map<String, List<String>> templates = {
    'Kesehatan': [
      'Minum air putih, jaga kesehatan',
      'Menyikat gigi',
      'Mandi',
      'Pergi tidur lebih awal',
      'Bangun pagi',
      'Minum vitamin atau obat',
      'Istirahat',
      'Makan buah-buahan',
    ],
    'Kehidupan': [
      'Belajar',
    ],
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Templat Tugas')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              for (final MapEntry(key: category, value: titles)
                  in templates.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 14, bottom: 10),
                  child: SectionTitle(category),
                ),
                AppPanel(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final title in titles) ...[
                        if (title != titles.first)
                          const Divider(indent: 56, endIndent: 16),
                        ListTile(
                          leading: Icon(habitIconFor(title, category)),
                          title: Text(title),
                          onTap: () => Navigator.pop(context, {
                            'title': title,
                            'category': category,
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context, 'custom'),
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Buat Kebiasaan Sendiri'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
