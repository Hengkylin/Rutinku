/// Mengubah catatan rilis GitHub (Markdown) menjadi teks biasa yang enak
/// dibaca pengguna: tanpa tautan, nama akun, dan bagian khusus pengembang.
/// Murni Dart, tanpa Flutter.
String releaseNotesText(String markdown) {
  final lines = <String>[];
  var skippingSection = false;

  final source = markdown
      .replaceAll('\r\n', '\n')
      .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
  for (final raw in source.split('\n')) {
    var line = raw.trim();

    final heading = RegExp(r'^#{1,6}\s+(.*)$').firstMatch(line);
    if (heading != null) {
      line = heading[1]!;
      // Judul bawaan "generate release notes" tidak menambah informasi.
      skippingSection = line.toLowerCase() == 'new contributors';
      if (line.toLowerCase().replaceAll('’', "'") == "what's changed") continue;
    }
    if (line.toLowerCase().startsWith('**full changelog**')) continue;
    if (skippingSection) continue;

    line = line
        // "Perbaiki X by @akun in https://..." -> "Perbaiki X"
        .replaceFirst(RegExp(r'\s+by @\S+ in https?://\S+$'), '')
        .replaceAllMapped(
          RegExp(r'\[([^\]]+)\]\([^)]*\)'),
          (match) => match[1]!,
        )
        .replaceAll(RegExp(r'\*\*|__|`'), '')
        .replaceFirst(RegExp(r'^[*+-]\s+'), '• ');

    // Paling banyak satu baris kosong berturut-turut.
    if (line.isEmpty && (lines.isEmpty || lines.last.isEmpty)) continue;
    lines.add(line);
  }
  return lines.join('\n').trim();
}
