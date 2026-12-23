import '../models/habit_model.dart';
import '../utils/date_id.dart';

/// Ringkasan satu hari dari semua rutinitas.
///
/// [scheduled] hanya menghitung rutinitas yang dijadwalkan hari itu, sudah
/// ada pada tanggal itu, dan tidak sedang diliburkan.
class DaySummary {
  const DaySummary({
    required this.date,
    required this.scheduled,
    required this.done,
  });

  final DateTime date;
  final int scheduled;
  final int done;

  bool get isEmpty => scheduled == 0;

  bool get isComplete => scheduled > 0 && done >= scheduled;

  /// Bagian yang selesai, 0.0 sampai 1.0.
  double get fraction => scheduled == 0 ? 0 : done / scheduled;

  @override
  bool operator ==(Object other) =>
      other is DaySummary &&
      other.date == date &&
      other.scheduled == scheduled &&
      other.done == done;

  @override
  int get hashCode => Object.hash(date, scheduled, done);
}

/// Jumlah hari selesai dibanding hari yang seharusnya dikerjakan.
class Tally {
  const Tally(this.done, this.scheduled);

  final int done;
  final int scheduled;

  int get missed => scheduled - done;

  /// Persentase 0 sampai 100.
  double get percent => scheduled == 0 ? 0 : done / scheduled * 100;
}

/// Analitik kebiasaan (logika data murni, tanpa UI maupun penyimpanan).
///
/// Semua perhitungan memakai tanggal acuan [now] (default: hari ini) dan
/// definisi "selesai" dari `HabitModel.isCompletedOn()`, sehingga habit
/// progresif (`targetValue > 1`) ikut dihitung dengan benar.
class AnalyticsService {
  AnalyticsService(this.habits, {DateTime? now})
      : now = DateId.only(now ?? DateTime.now());

  final List<HabitModel> habits;
  final DateTime now;

  static const int consistencyWindowDays = 30;
  static const int missedDayWindowDays = 28; // 4 minggu
  static const int weekLength = 7;

  /// Nama hari sesuai `DateTime.weekday` (1 = Senin ... 7 = Minggu).
  static const List<String> dayNames = DateId.days;

  /// Tanggal mulai rutinitas dicatat: tanggal dibuat (dari `id`, yang berisi
  /// waktu pembuatan dalam milidetik) atau record pertamanya bila lebih awal
  /// (check-in mundur lewat Kalender). `null` jika tidak diketahui, mis. id
  /// dari data lama. Hari sebelum tanggal ini bukan kegagalan.
  static DateTime? trackedSince(HabitModel habit) {
    final millis = int.tryParse(habit.id);
    // Di luar rentang ini id bukan stempel waktu (2020 sampai 2100).
    if (millis == null || millis < 1577836800000 || millis > 4102444800000) {
      return null;
    }
    var since = DateId.only(DateTime.fromMillisecondsSinceEpoch(millis));
    for (final record in habit.records) {
      final date = DateTime.tryParse(record.date);
      if (date != null && date.isBefore(since)) since = DateId.only(date);
    }
    return since;
  }

  /// [trackedSince], tetapi tidak pernah sesudah [now]: rutinitas yang dibuat
  /// lalu jam HP dimundurkan (atau pindah zona waktu) tetap terhitung hari ini.
  DateTime? _since(HabitModel habit) {
    final since = trackedSince(habit);
    final today = _daysAgo(0);
    return since != null && since.isAfter(today) ? today : since;
  }

  /// Apakah [habit] seharusnya dikerjakan pada [day].
  static bool _isDue(HabitModel habit, DateTime day, DateTime? since) =>
      habit.isScheduledOn(day) && (since == null || !day.isBefore(since));

  // ---------------------------------------------------------------------------
  // Per hari
  // ---------------------------------------------------------------------------

  DaySummary daySummary(DateTime day) => _daySummary(
        DateId.only(day),
        {for (final h in habits) h.id: _since(h)},
      );

  /// [count] hari terakhir, urut dari yang terlama sampai [now].
  List<DaySummary> recentDays(int count) {
    final since = {for (final h in habits) h.id: _since(h)};
    return [
      for (var i = count - 1; i >= 0; i--) _daySummary(_daysAgo(i), since),
    ];
  }

  DaySummary _daySummary(DateTime day, Map<String, DateTime?> since) {
    var scheduled = 0;
    var done = 0;
    for (final habit in habits) {
      if (habit.isRestOn(day) || !_isDue(habit, day, since[habit.id])) continue;
      scheduled++;
      if (habit.isCompletedOn(day)) done++;
    }
    return DaySummary(date: day, scheduled: scheduled, done: done);
  }

  // ---------------------------------------------------------------------------
  // Konsistensi
  // ---------------------------------------------------------------------------

  /// Habit dengan penyelesaian terbaik dalam 30 hari terakhir. Urutan memakai
  /// `(selesai + 1) / (terjadwal + 2)`, supaya rutinitas yang baru sehari
  /// dibuat (1 dari 1) tidak mengalahkan yang terjaga sebulan (29 dari 30).
  /// Jika sama, dipilih yang streak-nya (per [now]) lebih tinggi; jika masih
  /// sama, yang lebih dulu ada di list. `null` jika tidak ada habit.
  HabitModel? getMostConsistentHabit() {
    HabitModel? best;
    var bestScore = -1.0;
    var bestStreak = -1;

    for (final habit in habits) {
      final t = tally(habit, startDaysAgo: 0, days: consistencyWindowDays);
      final score = (t.done + 1) / (t.scheduled + 2);
      final streak = habit.streakCountOn(now);
      final tie = (score - bestScore).abs() < 1e-9;
      if (tie ? streak > bestStreak : score > bestScore) {
        best = habit;
        bestScore = score;
        bestStreak = streak;
      }
    }
    return best;
  }

  /// Hari selesai dan hari terjadwal untuk [habit] dalam [days] hari, mundur
  /// mulai dari [startDaysAgo] hari sebelum [now].
  Tally tally(HabitModel habit, {required int startDaysAgo, required int days}) {
    final since = _since(habit);
    var done = 0;
    var scheduled = 0;
    for (var i = startDaysAgo; i < startDaysAgo + days; i++) {
      final day = _daysAgo(i);
      // Libur ('rest') tidak dihitung, sama seperti di [daySummary].
      if (habit.isRestOn(day) || !_isDue(habit, day, since)) continue;
      scheduled++;
      if (habit.isCompletedOn(day)) done++;
    }
    return Tally(done, scheduled);
  }

  /// Persentase (0–100) hari selesai untuk [habit] dalam rentang tersebut.
  /// Hanya hari yang dijadwalkan yang dihitung (jadwal Sen/Rab/Jum -> pembagi
  /// 3 per minggu), dan hanya sejak rutinitas dibuat.
  double completionRate(
    HabitModel habit, {
    required int startDaysAgo,
    required int days,
  }) =>
      tally(habit, startDaysAgo: startDaysAgo, days: days).percent;

  // ---------------------------------------------------------------------------
  // Hari yang terlewat
  // ---------------------------------------------------------------------------

  /// Jumlah kegagalan per hari (indeks 0 = Senin) dalam 4 minggu terakhir.
  ///
  /// Terhitung gagal: hari terjadwal yang sudah lewat dan tidak selesai,
  /// termasuk hari yang sama sekali tidak dibuka (tanpa record). Libur
  /// (`'rest'`) bukan kegagalan. Hari ini baru terhitung bila sengaja
  /// ditandai "Lewati", karena harinya belum habis.
  /// Rutinitas yang tanggal mulainya tidak diketahui hanya dinilai dari
  /// record yang ada.
  List<int> missedPerWeekday() {
    final missed = List<int>.filled(7, 0);
    for (final habit in habits) {
      final since = _since(habit);
      for (var i = 0; i < missedDayWindowDays; i++) {
        final day = _daysAgo(i);
        if (!_isDue(habit, day, since)) continue;
        final record = habit.getRecordOn(day);
        if (record?.status == 'rest' || habit.isCompletedOn(day)) continue;
        if (i == 0 && record?.status != 'skipped') continue;
        if (record == null && since == null) continue;
        missed[day.weekday - 1]++;
      }
    }
    return missed;
  }

  /// Nama hari (mis. "Selasa") dengan kegagalan terbanyak dalam 4 minggu
  /// terakhir (lihat [missedPerWeekday]). Jika seri, dipilih hari paling awal
  /// dalam urutan Senin–Minggu. `null` jika tidak ada kegagalan.
  String? getMostMissedDay() {
    final missed = missedPerWeekday();
    var maxIndex = -1;
    for (var i = 0; i < missed.length; i++) {
      if (missed[i] > 0 && (maxIndex == -1 || missed[i] > missed[maxIndex])) {
        maxIndex = i;
      }
    }
    return maxIndex == -1 ? null : dayNames[maxIndex];
  }

  // ---------------------------------------------------------------------------
  // Mingguan
  // ---------------------------------------------------------------------------

  /// Selisih persentase penyelesaian semua habit: 7 hari terakhir
  /// (hari ke-1..7, termasuk hari ini) dikurangi 7 hari sebelumnya
  /// (hari ke-8..14). Positif = membaik, negatif = menurun.
  double getWeeklyProgressComparison() {
    final rates = getWeeklyCompletionRates();
    return rates.thisWeek - rates.lastWeek;
  }

  /// Persentase penyelesaian gabungan (0–100) untuk 7 hari terakhir
  /// (`thisWeek`) dan 7 hari sebelumnya (`lastWeek`).
  ({double thisWeek, double lastWeek}) getWeeklyCompletionRates() => (
        thisWeek: weekTally(0).percent,
        lastWeek: weekTally(1).percent,
      );

  /// `false` jika belum ada rutinitas pada 7 hari sebelumnya, sehingga
  /// perbandingan mingguan belum berarti apa-apa.
  bool get hasPreviousWeek => weekTally(1).scheduled > 0;

  /// Gabungan semua habit untuk 7 hari, [weeksAgo] minggu sebelum [now].
  Tally weekTally(int weeksAgo) {
    var done = 0;
    var scheduled = 0;
    for (final habit in habits) {
      final t = tally(
        habit,
        startDaysAgo: weeksAgo * weekLength,
        days: weekLength,
      );
      done += t.done;
      scheduled += t.scheduled;
    }
    return Tally(done, scheduled);
  }

  /// Aritmetika kalender (bukan `Duration`) agar aman dari pergeseran DST.
  DateTime _daysAgo(int days) => DateId.shift(now, -days);
}
