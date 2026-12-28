import 'package:flutter/material.dart';

/// Ikon rutinitas dari kata pada judulnya, lalu dari kategorinya.
///
/// Kata dicocokkan utuh: "air" cocok dengan "Minum Air" tetapi tidak dengan
/// "Main Sepak Bola Bairut". Urutan penting: "minum obat" harus dikenali
/// sebagai obat sebelum "minum" dikenali sebagai air.
IconData habitIconFor(String title, [String? category]) {
  for (final (pattern, icon) in _byTitle) {
    if (pattern.hasMatch(title)) return icon;
  }
  for (final (pattern, icon) in _byCategory) {
    if (category != null && pattern.hasMatch(category)) return icon;
  }
  return Icons.repeat_rounded;
}

RegExp _words(String alternatives) =>
    RegExp('(?:^|[^a-z])(?:$alternatives)(?:\$|[^a-z])', caseSensitive: false);

final _byTitle = <(RegExp, IconData)>[
  (
    _words('obat|pil|vitamin|suplemen|tablet'),
    Icons.medication_outlined,
  ),
  (_words('sikat|menyikat|gigi'), Icons.clean_hands_outlined),
  (_words('mandi|keramas'), Icons.shower_outlined),
  (_words('tidur|istirahat'), Icons.bedtime_outlined),
  (_words('bangun|subuh'), Icons.wb_twilight_outlined),
  (
    _words('sholat|salat|shalat|ngaji|mengaji|quran|dzikir|zikir'),
    Icons.mosque_outlined,
  ),
  (_words('jalan|berjalan|langkah'), Icons.directions_walk),
  (_words('lari|berlari|jogging|joging'), Icons.directions_run),
  (_words('sepeda|bersepeda|gowes'), Icons.directions_bike_outlined),
  (_words('renang|berenang'), Icons.pool_outlined),
  (
    _words('olahraga|berolahraga|gym|senam|workout|push ?up|sit ?up|plank'),
    Icons.fitness_center,
  ),
  (
    _words('yoga|meditasi|bermeditasi|napas|peregangan|meregangkan|syukur'),
    Icons.self_improvement,
  ),
  (_words('baca|membaca|buku|novel'), Icons.menu_book_outlined),
  (
    _words('belajar|kuliah|kursus|sekolah|tugas|pr|hafalan'),
    Icons.school_outlined,
  ),
  (_words('tulis|menulis|jurnal|diary|catat|mencatat'), Icons.edit_note),
  (_words('ngoding|coding|kode|program'), Icons.code),
  (_words('gambar|menggambar|melukis|desain'), Icons.palette_outlined),
  (_words('musik|gitar|piano|lagu|bernyanyi'), Icons.music_note_outlined),
  (
    _words('makan|sarapan|sayur|buah|masak|memasak|bekal'),
    Icons.restaurant_outlined,
  ),
  (_words('air|minum|hidrasi'), Icons.water_drop_outlined),
  (_words('cuci|mencuci|baju|setrika'), Icons.local_laundry_service_outlined),
  (
    _words('bersih|bersihkan|membersihkan|rapikan|merapikan|sapu|menyapu|'
        'pel|beres|kamar'),
    Icons.cleaning_services_outlined,
  ),
  (_words('siram|menyiram|tanaman|kebun'), Icons.local_florist_outlined),
  (
    _words('uang|nabung|menabung|tabungan|anggaran|keuangan|belanja'),
    Icons.savings_outlined,
  ),
  (_words('kerja|bekerja|rapat|email|laporan'), Icons.work_outline),
  (
    _words('keluarga|teman|orang tua|telepon|menelepon|hubungi'),
    Icons.people_outline,
  ),
];

final _byCategory = <(RegExp, IconData)>[
  (_words('kesehatan|sehat'), Icons.favorite_border),
  (_words('olahraga|kebugaran'), Icons.fitness_center),
  (_words('belajar|pendidikan|pengembangan diri'), Icons.school_outlined),
  (_words('kerja|pekerjaan|produktivitas'), Icons.work_outline),
  (_words('ibadah|spiritual|rohani'), Icons.self_improvement),
  (_words('keuangan'), Icons.savings_outlined),
  (_words('rumah|kehidupan'), Icons.home_outlined),
];
