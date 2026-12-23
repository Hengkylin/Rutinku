/// Tanggal dalam bahasa Indonesia untuk seluruh aplikasi.
///
/// Sengaja tidak memakai `DateFormat(..., 'id_ID')`: format berlokal baru
/// bisa dipakai setelah `initializeDateFormatting()`, dan tanpa itu layar
/// refleksi gagal dibuka (LocaleDataException).
abstract final class DateId {
  /// Nama hari sesuai `DateTime.weekday` (indeks 0 = Senin).
  static const List<String> days = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const List<String> daysShort = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  static const List<String> months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> monthsShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static String day(DateTime d) => days[d.weekday - 1];

  static String dayShort(DateTime d) => daysShort[d.weekday - 1];

  /// "12 November 2026"
  static String date(DateTime d) => '${d.day} ${months[d.month - 1]} ${d.year}';

  /// "Kamis, 12 November 2026"
  static String fullDate(DateTime d) => '${day(d)}, ${date(d)}';

  /// "Kamis, 12 November"
  static String dayMonth(DateTime d) =>
      '${day(d)}, ${d.day} ${months[d.month - 1]}';

  /// "Kam, 12 Nov"
  static String shortDate(DateTime d) =>
      '${dayShort(d)}, ${d.day} ${monthsShort[d.month - 1]}';

  /// "November 2026"
  static String monthYear(DateTime d) => '${months[d.month - 1]} ${d.year}';

  /// Kunci penyimpanan "yyyy-MM-dd".
  static String key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Tanggal tanpa jam.
  static DateTime only(DateTime d) => DateTime(d.year, d.month, d.day);

  /// [d] digeser [days] hari kalender. Bukan `Duration`, supaya tidak
  /// meleset satu hari di zona waktu yang mengenal perubahan jam (DST).
  static DateTime shift(DateTime d, int days) =>
      DateTime(d.year, d.month, d.day + days);

  /// "besok", "hari ini", "kemarin", atau "Kam, 12 Nov".
  static String relative(DateTime d, DateTime today) {
    final target = only(d);
    final base = only(today);
    if (target == base) return 'hari ini';
    if (target == shift(base, -1)) return 'kemarin';
    if (target == shift(base, 1)) return 'besok';
    return shortDate(target);
  }
}
