import 'dart:math' as math;

import '../models/habit_model.dart';
import '../utils/date_id.dart';
import 'analytics_service.dart';

/// Topik yang bisa dijawab asisten.
enum AssistantTopic {
  today,
  tomorrow,
  week,
  missedDays,
  consistent,
  attention,
  suggestions,
  streaks,
  habit,
  help,
  privacy,
  greeting,
  thanks,
  unknown,
}

/// Satu baris data di bawah jawaban, mis. "Lari Pagi", "6 dari 12", 0.5.
class AssistantRow {
  const AssistantRow(this.label, this.value, {this.fraction});

  final String label;
  final String value;

  /// 0 sampai 1 untuk batang di bawah baris; `null` = tanpa batang.
  final double? fraction;
}

/// Usulan perubahan untuk satu rutinitas beserta buktinya. Hanya berisi hal
/// yang diubah, supaya diterapkan ke data terbaru ketika dibuka, bukan ke
/// salinan lama saat jawaban ini dibuat.
class AssistantProposal {
  const AssistantProposal({
    required this.habitId,
    required this.habitTitle,
    required this.evidence,
    required this.actionLabel,
    this.targetValue,
    this.scheduledDays,
    this.parentHabitId,
  });

  final String habitId;
  final String habitTitle;
  final String evidence;
  final String actionLabel;
  final int? targetValue;
  final List<int>? scheduledDays;
  final String? parentHabitId;

  HabitModel applyTo(HabitModel habit) => habit.copyWith(
        targetValue: targetValue,
        scheduledDays: scheduledDays,
        parentHabitId: parentHabitId,
      );
}

/// Jawaban asisten.
class AssistantReply {
  const AssistantReply({
    required this.topic,
    required this.text,
    this.rows = const [],
    this.proposals = const [],
    this.note,
    this.followUps = const [],
  });

  final AssistantTopic topic;
  final String text;
  final List<AssistantRow> rows;
  final List<AssistantProposal> proposals;

  /// Batasan data atau cara menghitungnya.
  final String? note;

  /// Pertanyaan lanjutan yang relevan.
  final List<String> followUps;
}

/// Asisten rutinitas: aturan dan hitungan di perangkat, tanpa internet dan
/// tanpa model bahasa. Semua angka berasal dari [AnalyticsService], jadi
/// jawabannya selalu sama dengan halaman Analitik dan Kalender.
///
/// Kalau catatannya belum cukup, jawabannya bilang begitu, bukan menebak.
class AssistantService {
  AssistantService(this.habits, {required DateTime now})
      : now = DateId.only(now),
        _analytics = AnalyticsService(habits, now: now);

  final List<HabitModel> habits;
  final DateTime now;
  final AnalyticsService _analytics;

  /// Rentang evaluasi: 4 minggu penuh sebelum hari ini, sehingga setiap hari
  /// dalam seminggu punya jumlah kesempatan yang sama. Hari ini tidak ikut
  /// karena belum habis.
  static const int windowDays = 28;

  /// Jadwal minimum yang sudah lewat sebelum sebuah rutinitas dinilai.
  static const int minScheduled = 7;

  static const askToday = 'Apa yang belum selesai hari ini?';
  static const askWeek = 'Rangkum minggu ini';
  static const askSuggestions = 'Beri saran';
  static const askMissedDays = 'Hari apa yang sering terlewat?';
  static const askAttention = 'Mana yang perlu perhatian?';
  static const askConsistent = 'Mana yang paling konsisten?';
  static const askStreaks = 'Berapa hari beruntun saya?';
  static const askTomorrow = 'Jadwal besok apa saja?';
  static const askHelp = 'Kamu bisa apa saja?';

  // ---------------------------------------------------------------------------
  // Memahami pertanyaan
  // ---------------------------------------------------------------------------

  static String _normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Kata yang menandai topik, sehingga tidak dianggap menyebut rutinitas.
  static const _topicWords = {
    'hari', 'minggu', 'bulan', 'pagi', 'siang', 'sore', 'malam', 'besok',
    'jadwal', 'saran', 'rutinitas', 'kebiasaan', 'selesai', 'belum', 'paling',
    'sering', 'sebelum', 'sesudah', 'setiap', 'pukul', 'lebih', 'yang',
    'dengan', 'untuk', 'terlewat', 'konsisten', 'beruntun', 'bantu', 'data',
    'catatan', 'target', 'pengingat', 'senin', 'selasa', 'rabu', 'kamis',
    'jumat', 'sabtu', //
  };

  /// Pola per topik, diperiksa berurutan: yang lebih khusus lebih dulu.
  static final List<(AssistantTopic, RegExp)> _patterns = [
    (
      AssistantTopic.help,
      RegExp(r'\b(bisa apa|bantuan|help|apa saja yang bisa|cara pakai|fitur)\b'),
    ),
    (
      AssistantTopic.privacy,
      RegExp(r'\b(privasi|internet|offline|online|rahasia|dikirim|data saya|'
          r'data ku|dataku)\b'),
    ),
    (
      AssistantTopic.suggestions,
      RegExp(r'\b(saran\w*|sarankan|menyarankan|rekomendasi\w*|tips|usul\w*|'
          r'sebaiknya|perbaik\w*|memperbaiki|tingkatkan|meningkatkan|ide)\b'),
    ),
    (
      AssistantTopic.consistent,
      RegExp(r'\b(konsisten|konsistensi|rajin|terbaik|terjaga|andalan)\b'),
    ),
    (
      AssistantTopic.attention,
      RegExp(r'\b(perhatian|jarang|tertinggal|terburuk|terlemah|lemah|'
          r'menurun|malas|mana yang (sering )?terlewat)\b'),
    ),
    (
      AssistantTopic.missedDays,
      RegExp(r'\b(hari apa|hari mana|hari yang|terlewat\w*|terlewati|bolong|'
          r'absen|lupa)\b'),
    ),
    (
      AssistantTopic.streaks,
      RegExp(r'\b(beruntun|streak|berturut)\b'),
    ),
    (
      AssistantTopic.tomorrow,
      RegExp(r'\b(besok|esok)\b'),
    ),
    (
      AssistantTopic.today,
      RegExp(r'\b(hari ini|sekarang|belum selesai|belum dikerjakan|sisa|'
          r'tersisa|jadwal)\b'),
    ),
    (
      AssistantTopic.week,
      RegExp(r'\b(minggu\w*|seminggu|pekan|sepekan|ringkas\w*|rangkum\w*|'
          r'rekap\w*|laporan|progres|perkembangan|statistik|bulan)\b'),
    ),
    (
      AssistantTopic.thanks,
      RegExp(r'\b(terima ?kasih|makasih|trims|thanks)\b'),
    ),
    (
      AssistantTopic.greeting,
      RegExp(r'^(halo|hallo|hai|hi|hey|assalamualaikum|permisi|tes|'
          r'selamat (pagi|siang|sore|malam)|pagi|siang|sore|malam)\b'),
    ),
  ];

  /// Topik dari [question] (di luar pertanyaan tentang satu rutinitas).
  static AssistantTopic topicOf(String question) {
    final text = _normalize(question);
    for (final (topic, pattern) in _patterns) {
      if (pattern.hasMatch(text)) return topic;
    }
    return AssistantTopic.unknown;
  }

  /// Rutinitas yang disebut dalam [question]: judul lengkapnya, atau satu kata
  /// khas yang hanya dimiliki satu rutinitas ("lari" → "Lari Pagi").
  HabitModel? habitIn(String question) {
    final text = ' ${_normalize(question)} ';
    HabitModel? best;
    for (final habit in habits) {
      final title = _normalize(habit.title);
      if (title.isEmpty || !text.contains(' $title ')) continue;
      // Judul terpanjang menang: "Baca Buku Harian" di atas "Baca Buku".
      if (best == null || title.length > _normalize(best.title).length) {
        best = habit;
      }
    }
    if (best != null && !_topicWords.contains(_normalize(best.title))) {
      return best;
    }

    final words = text.trim().split(' ').toSet();
    final matches = habits.where((habit) {
      return _normalize(habit.title)
          .split(' ')
          .any((w) => w.length >= 4 && !_topicWords.contains(w) && words.contains(w));
    }).toList();
    return matches.length == 1 ? matches.single : null;
  }

  // ---------------------------------------------------------------------------
  // Jawaban
  // ---------------------------------------------------------------------------

  AssistantReply reply(String question) {
    final habit = habitIn(question);
    if (habit != null) return _habitReply(habit);

    final topic = topicOf(question);
    return switch (topic) {
      AssistantTopic.help => _help(),
      AssistantTopic.privacy => const AssistantReply(
          topic: AssistantTopic.privacy,
          text: 'Jawaban saya dihitung di HP ini dari catatan rutinitasmu. '
              'Pertanyaan dan jawabannya tidak dikirim ke mana pun, dan '
              'percakapan ini hilang saat aplikasi ditutup.',
          note: 'Cadangan rutinitas ke cloud diatur terpisah di Cloud Sync.',
          followUps: [askWeek, askHelp],
        ),
      AssistantTopic.thanks => const AssistantReply(
          topic: AssistantTopic.thanks,
          text: 'Sama-sama.',
          followUps: [askToday, askTomorrow],
        ),
      _ when habits.isEmpty => const AssistantReply(
          topic: AssistantTopic.unknown,
          text: 'Belum ada rutinitas untuk dibaca. Tambahkan satu di tab '
              'Tugas, lalu check-in beberapa hari. Setelah itu saya bisa '
              'merangkum dan memberi saran.',
          followUps: [askHelp],
        ),
      AssistantTopic.today => _today(),
      AssistantTopic.tomorrow => _tomorrow(),
      AssistantTopic.week => _week(),
      AssistantTopic.missedDays => _missedDays(),
      AssistantTopic.consistent => _consistent(),
      AssistantTopic.attention => _attention(),
      AssistantTopic.suggestions => _suggestions(),
      AssistantTopic.streaks => _streaks(),
      AssistantTopic.greeting => _opening(AssistantTopic.greeting),
      AssistantTopic.habit || AssistantTopic.unknown => const AssistantReply(
          topic: AssistantTopic.unknown,
          text: 'Saya belum bisa menjawab itu. Saya hanya membaca catatan '
              'rutinitas di HP ini, misalnya ringkasan, hari yang sering '
              'terlewat, dan saran jadwal.',
          followUps: [askWeek, askSuggestions, askHelp],
        ),
    };
  }

  /// Isi layar sebelum ada pertanyaan.
  AssistantReply opening() => habits.isEmpty
      ? const AssistantReply(
          topic: AssistantTopic.greeting,
          text: 'Belum ada rutinitas untuk dibaca. Tambahkan satu di tab '
              'Tugas, lalu kembali ke sini setelah beberapa hari check-in.',
          followUps: [askHelp],
        )
      : _opening(AssistantTopic.greeting);

  AssistantReply _opening(AssistantTopic topic) {
    final day = _analytics.daySummary(now);
    final week = _analytics.weekTally(0);
    final today = day.isEmpty
        ? 'Hari ini tidak ada jadwal.'
        : day.isComplete
            ? 'Semua rutinitas hari ini sudah selesai.'
            : 'Hari ini ${day.done} dari ${day.scheduled} rutinitas selesai.';
    return AssistantReply(
      topic: topic,
      text: week.scheduled == 0
          ? today
          : '$today Dalam 7 hari terakhir ${week.done} dari '
              '${week.scheduled} jadwal terpenuhi.',
      followUps: [
        askSuggestions,
        askWeek,
        if (!day.isEmpty && !day.isComplete) askToday,
        askMissedDays,
        askAttention,
        askTomorrow,
      ],
    );
  }

  AssistantReply _help() => AssistantReply(
        topic: AssistantTopic.help,
        text: 'Saya membaca catatan rutinitasmu lalu merangkum, mencari pola, '
            'dan mengusulkan perubahan. Pilih salah satu di bawah, atau tulis '
            'nama rutinitas untuk melihat rinciannya.',
        note: 'Saya tidak bisa menjawab hal di luar catatan rutinitas.',
        followUps: [
          askToday,
          askWeek,
          askSuggestions,
          askMissedDays,
          askAttention,
          askConsistent,
          askStreaks,
          askTomorrow,
          if (habits.isNotEmpty) habits.first.title,
        ],
      );

  static String _countOf(Tally t) => '${t.done} dari ${t.scheduled}';

  AssistantReply _today() {
    final scheduled = habits
        .where((h) => h.isScheduledOn(now) && !h.isRestOn(now))
        .toList();
    if (scheduled.isEmpty) {
      return AssistantReply(
        topic: AssistantTopic.today,
        text: 'Tidak ada rutinitas yang dijadwalkan hari ini, '
            '${DateId.dayMonth(now)}.',
        followUps: const [askTomorrow, askWeek],
      );
    }
    final open = scheduled.where((h) => !h.isCompletedOn(now)).toList()
      ..sort(_byReminder);
    return AssistantReply(
      topic: AssistantTopic.today,
      text: open.isEmpty
          ? 'Semua rutinitas hari ini sudah selesai.'
          : '${scheduled.length - open.length} dari ${scheduled.length} sudah '
              'selesai. Yang masih tersisa:',
      rows: [
        for (final h in open)
          AssistantRow(
            h.title,
            h.targetValue > 1
                ? '${h.getRecordOn(now)?.currentValue ?? 0} / ${h.targetValue}'
                    '${h.unit == null ? '' : ' ${h.unit}'}'
                : _reminderText(h),
          ),
      ],
      followUps: [
        if (open.isEmpty) askTomorrow,
        askWeek,
        askSuggestions,
      ],
    );
  }

  AssistantReply _tomorrow() {
    final day = DateId.shift(now, 1);
    final scheduled = habits.where((h) => h.isScheduledOn(day)).toList()
      ..sort(_byReminder);
    return AssistantReply(
      topic: AssistantTopic.tomorrow,
      text: scheduled.isEmpty
          ? 'Besok, ${DateId.dayMonth(day)}, tidak ada jadwal.'
          : 'Besok, ${DateId.dayMonth(day)}, ada ${scheduled.length} '
              'rutinitas.',
      rows: [
        for (final h in scheduled) AssistantRow(h.title, _reminderText(h)),
      ],
      followUps: const [askToday, askMissedDays],
    );
  }

  AssistantReply _week() {
    final current = _analytics.weekTally(0);
    final previous = _analytics.weekTally(1);
    if (current.scheduled == 0) {
      return const AssistantReply(
        topic: AssistantTopic.week,
        text: 'Belum ada jadwal dalam 7 hari terakhir, jadi belum ada yang '
            'bisa dirangkum.',
        followUps: [askTomorrow, askHelp],
      );
    }
    final points = (current.percent - previous.percent).round();
    final comparison = previous.scheduled == 0
        ? 'Belum ada minggu sebelumnya untuk dibandingkan.'
        : points == 0
            ? 'Sama dengan 7 hari sebelumnya.'
            : '${points > 0 ? 'Naik' : 'Turun'} ${points.abs()} poin dari 7 '
                'hari sebelumnya (${_countOf(previous)}).';
    final rows = [
      for (final h in habits)
        (h, _analytics.tally(h, startDaysAgo: 0, days: 7)),
    ].where((e) => e.$2.scheduled > 0).toList()
      ..sort((a, b) => b.$2.percent.compareTo(a.$2.percent));
    return AssistantReply(
      topic: AssistantTopic.week,
      text: 'Dalam 7 hari terakhir ${_countOf(current)} jadwal selesai, '
          'atau ${current.percent.round()}%. $comparison',
      rows: [
        for (final (h, t) in rows)
          AssistantRow(h.title, _countOf(t), fraction: t.percent / 100),
      ],
      note: 'Hari ini ikut dihitung walaupun belum habis.',
      followUps: const [askSuggestions, askMissedDays, askStreaks],
    );
  }

  AssistantReply _missedDays() {
    final missed = _analytics.missedPerWeekday();
    final total = missed.fold(0, (a, b) => a + b);
    if (total == 0) {
      return const AssistantReply(
        topic: AssistantTopic.missedDays,
        text: 'Tidak ada jadwal yang terlewat dalam 28 hari terakhir.',
        followUps: [askConsistent, askStreaks],
      );
    }
    final most = missed.reduce(math.max);
    final days = [
      for (var i = 0; i < 7; i++)
        if (missed[i] == most) DateId.days[i],
    ];
    return AssistantReply(
      topic: AssistantTopic.missedDays,
      text: '${_join(days)} paling sering terlewat: $most dari $total jadwal '
          'yang tidak selesai dalam 28 hari terakhir'
          '${days.length > 1 ? ', masing-masing' : ''}.',
      rows: [
        for (var i = 0; i < 7; i++)
          AssistantRow(
            DateId.days[i],
            '${missed[i]} kali',
            fraction: missed[i] / most,
          ),
      ],
      followUps: const [askSuggestions, askAttention],
    );
  }

  /// Rutinitas dengan catatan yang cukup, beserta hasil 28 hari terakhir.
  List<(HabitModel, Tally)> _measured() => [
        for (final h in habits)
          (h, _analytics.tally(h, startDaysAgo: 1, days: windowDays)),
      ].where((e) => e.$2.scheduled >= minScheduled).toList();

  AssistantReply _notEnough(AssistantTopic topic) {
    final most = habits
        .map((h) =>
            _analytics.tally(h, startDaysAgo: 1, days: windowDays).scheduled)
        .fold(0, math.max);
    return AssistantReply(
      topic: topic,
      text: 'Catatannya belum cukup. Saya butuh paling sedikit $minScheduled '
          'jadwal yang sudah lewat untuk menilai sebuah rutinitas, dan yang '
          'terbanyak saat ini baru $most.',
      followUps: const [askToday, askTomorrow],
    );
  }

  AssistantReply _consistent() {
    final measured = _measured()
      ..sort((a, b) => b.$2.percent.compareTo(a.$2.percent));
    if (measured.isEmpty) return _notEnough(AssistantTopic.consistent);
    final (best, tally) = measured.first;
    return AssistantReply(
      topic: AssistantTopic.consistent,
      text: tally.done == 0
          ? 'Belum ada yang selesai dalam 28 hari terakhir.'
          : '${best.title} paling terjaga: ${_countOf(tally)} kali dalam 28 '
              'hari terakhir.',
      rows: _rateRows(measured.take(5)),
      followUps: const [askAttention, askStreaks],
    );
  }

  AssistantReply _attention() {
    final measured = _measured();
    if (measured.isEmpty) return _notEnough(AssistantTopic.attention);
    final low = measured.where((e) => e.$2.percent < 70).toList()
      ..sort((a, b) => a.$2.percent.compareTo(b.$2.percent));
    if (low.isEmpty) {
      return AssistantReply(
        topic: AssistantTopic.attention,
        text: 'Tidak ada yang mengkhawatirkan. Semua rutinitas yang datanya '
            'cukup selesai paling sedikit 70% dalam 28 hari terakhir.',
        rows: _rateRows(measured),
        followUps: const [askConsistent, askWeek],
      );
    }
    return AssistantReply(
      topic: AssistantTopic.attention,
      text: '${low.first.$1.title} paling butuh perhatian: '
          '${_countOf(low.first.$2)} kali dalam 28 hari terakhir.',
      rows: _rateRows(low.take(5)),
      note: 'Yang ditampilkan adalah rutinitas di bawah 70%.',
      followUps: [askSuggestions, low.first.$1.title],
    );
  }

  static List<AssistantRow> _rateRows(Iterable<(HabitModel, Tally)> entries) => [
        for (final (h, t) in entries)
          AssistantRow(h.title, _countOf(t), fraction: t.percent / 100),
      ];

  AssistantReply _streaks() {
    final streaks = [
      for (final h in habits) (h, h.streakCountOn(now)),
    ].where((e) => e.$2 > 0).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    if (streaks.isEmpty) {
      return const AssistantReply(
        topic: AssistantTopic.streaks,
        text: 'Belum ada yang beruntun. Hari beruntun mulai dihitung lagi '
            'begitu satu rutinitas selesai.',
        followUps: [askToday, askSuggestions],
      );
    }
    final (best, days) = streaks.first;
    return AssistantReply(
      topic: AssistantTopic.streaks,
      text: '${best.title} paling panjang: $days hari beruntun.',
      rows: [
        for (final (h, count) in streaks)
          AssistantRow(h.title, '$count hari', fraction: count / days),
      ],
      note: 'Hari libur dan hari di luar jadwal tidak memutus hitungan.',
      followUps: const [askToday, askConsistent],
    );
  }

  AssistantReply _habitReply(HabitModel habit) {
    final month = _analytics.tally(habit, startDaysAgo: 1, days: windowDays);
    final week = _analytics.tally(habit, startDaysAgo: 0, days: 7);
    final missedDay = AnalyticsService([habit], now: now).getMostMissedDay();
    final proposal = _proposalFor(habit);
    return AssistantReply(
      topic: AssistantTopic.habit,
      text: month.scheduled == 0
          ? '${habit.title} belum punya jadwal yang sudah lewat.'
          : '${habit.title} selesai ${_countOf(month)} kali dalam 28 hari '
              'terakhir, atau ${month.percent.round()}%.',
      rows: [
        AssistantRow(
          'Hari ini',
          habit.isCompletedOn(now)
              ? 'Selesai'
              : habit.isRestOn(now)
                  ? 'Diliburkan'
                  : habit.isScheduledOn(now)
                      ? 'Belum selesai'
                      : 'Tidak dijadwalkan',
        ),
        AssistantRow('7 hari terakhir', _countOf(week)),
        AssistantRow('Beruntun', '${habit.streakCountOn(now)} hari'),
        AssistantRow('Jadwal', habit.scheduleLabel),
        AssistantRow('Pengingat', _reminderText(habit)),
        if (missedDay != null) AssistantRow('Sering terlewat', missedDay),
      ],
      proposals: [?proposal],
      note: month.scheduled < minScheduled
          ? 'Datanya masih sedikit, jadi belum ada saran untuk rutinitas ini.'
          : null,
      followUps: const [askSuggestions, askWeek],
    );
  }

  // ---------------------------------------------------------------------------
  // Saran
  // ---------------------------------------------------------------------------

  /// Jumlah usulan paling banyak dalam satu jawaban, supaya bisa dikerjakan.
  static const int maxProposals = 3;

  AssistantReply _suggestions() {
    final measured = _measured()
      ..sort((a, b) => a.$2.percent.compareTo(b.$2.percent));
    if (measured.isEmpty) return _notEnough(AssistantTopic.suggestions);

    final proposals = [
      for (final (h, _) in measured) ?_proposalFor(h),
    ].take(maxProposals).toList();
    if (proposals.isEmpty) {
      return AssistantReply(
        topic: AssistantTopic.suggestions,
        text: 'Belum ada yang perlu diubah. Pertahankan jadwal yang sekarang.',
        rows: _rateRows(measured),
        note: 'Dinilai dari 28 hari terakhir.',
        followUps: const [askConsistent, askStreaks],
      );
    }
    return AssistantReply(
      topic: AssistantTopic.suggestions,
      text: proposals.length == 1
          ? 'Ada satu perubahan yang layak dicoba:'
          : 'Ada ${proposals.length} perubahan yang layak dicoba, mulai dari '
              'yang paling sering terlewat:',
      proposals: proposals,
      note: 'Tidak ada yang berubah sebelum kamu menyimpannya di form.',
      followUps: const [askAttention, askMissedDays],
    );
  }

  /// Satu usulan paling tepat untuk [habit], atau `null` jika catatannya belum
  /// cukup atau rutinitasnya sudah berjalan baik.
  AssistantProposal? _proposalFor(HabitModel habit) {
    final tally = _analytics.tally(habit, startDaysAgo: 1, days: windowDays);
    if (tally.scheduled < minScheduled) return null;
    return _easeTarget(habit, tally) ??
        _freeWeekday(habit) ??
        _addReminder(habit, tally) ??
        _linkToAnchor(habit, tally);
  }

  /// Target angka yang jarang tercapai: turunkan ke nilai tengah catatannya.
  AssistantProposal? _easeTarget(HabitModel habit, Tally tally) {
    if (habit.targetValue <= 1 || tally.percent >= 50) return null;
    final values = [
      for (var i = 1; i <= windowDays; i++)
        habit.getRecordOn(DateId.shift(now, -i))?.currentValue ?? 0,
    ].where((v) => v > 0).toList()
      ..sort();
    if (values.length < 5) return null;
    final median = values[values.length ~/ 2];
    if (median >= habit.targetValue) return null;
    final unit = habit.unit == null ? '' : ' ${habit.unit}';
    return AssistantProposal(
      habitId: habit.id,
      habitTitle: habit.title,
      evidence: 'Target ${habit.targetValue}$unit tercapai '
          '${_countOf(tally)} kali. Pada hari yang kamu isi, nilai tengahnya '
          '$median$unit.',
      actionLabel: 'Turunkan target ke $median',
      targetValue: median,
    );
  }

  /// Satu hari yang hampir selalu gagal sementara hari lain berjalan baik:
  /// keluarkan hari itu dari jadwal.
  AssistantProposal? _freeWeekday(HabitModel habit) {
    final done = List<int>.filled(8, 0);
    final total = List<int>.filled(8, 0);
    for (var i = 1; i <= windowDays; i++) {
      final day = _analytics.tally(habit, startDaysAgo: i, days: 1);
      final weekday = DateId.shift(now, -i).weekday;
      total[weekday] += day.scheduled;
      done[weekday] += day.done;
    }
    final allDone = done.fold(0, (a, b) => a + b);
    final allTotal = total.fold(0, (a, b) => a + b);

    int? worst;
    for (var day = 1; day <= 7; day++) {
      if (total[day] < 3 || done[day] / total[day] > 0.25) continue;
      if (worst == null ||
          total[day] - done[day] > total[worst] - done[worst]) {
        worst = day;
      }
    }
    if (worst == null) return null;
    final otherTotal = allTotal - total[worst];
    final otherDone = allDone - done[worst];
    if (otherTotal < 4 || otherDone / otherTotal < 0.6) return null;

    final current =
        habit.isDaily ? const [1, 2, 3, 4, 5, 6, 7] : habit.scheduledDays;
    final name = DateId.days[worst - 1];
    return AssistantProposal(
      habitId: habit.id,
      habitTitle: habit.title,
      evidence: '$name terlewat ${total[worst] - done[worst]} dari '
          '${total[worst]} kali, sedangkan hari lain selesai $otherDone dari '
          '$otherTotal kali.',
      actionLabel: 'Liburkan setiap $name',
      scheduledDays: [
        for (final day in current)
          if (day != worst) day,
      ],
    );
  }

  AssistantProposal? _addReminder(HabitModel habit, Tally tally) {
    if (tally.percent >= 70 || (habit.reminderTime ?? '').trim().isNotEmpty) {
      return null;
    }
    return AssistantProposal(
      habitId: habit.id,
      habitTitle: habit.title,
      evidence: 'Selesai ${_countOf(tally)} kali dan belum punya pengingat.',
      actionLabel: 'Pilih jam pengingat',
    );
  }

  /// Jarak terjauh antara pemicu dan rutinitasnya. Lebih dari ini, "kerjakan
  /// sesudah" tidak lagi terasa sebagai satu rangkaian.
  static const int maxAnchorGapMinutes = 180;

  /// Sering terlewat padahal sudah diingatkan: kaitkan setelah rutinitas yang
  /// sudah terjaga dan jamnya tidak lama sebelumnya.
  AssistantProposal? _linkToAnchor(HabitModel habit, Tally tally) {
    if (tally.percent >= 60 || habit.parentHabitId != null) return null;
    final time = _minuteOfDay(habit);
    final anchors = _measured()
        .where((e) =>
            e.$2.percent >= 80 &&
            e.$1.isDaily &&
            _isJustBefore(_minuteOfDay(e.$1), time) &&
            !_dependsOn(e.$1, habit.id))
        .toList()
      ..sort((a, b) => b.$2.percent.compareTo(a.$2.percent));
    if (anchors.isEmpty) return null;
    final (anchor, anchorTally) = anchors.first;
    return AssistantProposal(
      habitId: habit.id,
      habitTitle: habit.title,
      evidence: 'Selesai ${_countOf(tally)} kali walaupun sudah diingatkan. '
          '${anchor.title} lebih terjaga (${_countOf(anchorTally)}), jadi bisa '
          'dijadikan pemicunya.',
      actionLabel: 'Kerjakan sesudah ${anchor.title}',
      parentHabitId: anchor.id,
    );
  }

  /// Menit sejak 00:00 dari jam pengingat; `null` jika tanpa pengingat.
  static int? _minuteOfDay(HabitModel habit) {
    final parts = (habit.reminderTime ?? '').trim().split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    return hour == null || minute == null ? null : hour * 60 + minute;
  }

  /// Jam yang tidak diketahui tidak menghalangi; pemakai yang memutuskan.
  static bool _isJustBefore(int? anchor, int? habit) {
    if (anchor == null || habit == null) return true;
    final gap = habit - anchor;
    return gap >= 0 && gap <= maxAnchorGapMinutes;
  }

  /// `true` jika [habit] adalah [id] atau turunannya, sehingga menautkan [id]
  /// ke [habit] akan membuat rantai melingkar.
  bool _dependsOn(HabitModel habit, String id) {
    final seen = <String>{};
    HabitModel? current = habit;
    while (current != null && seen.add(current.id)) {
      if (current.id == id) return true;
      final parentId = current.parentHabitId;
      current = habits.where((h) => h.id == parentId).firstOrNull;
    }
    return false;
  }

  // ---------------------------------------------------------------------------

  static String _reminderText(HabitModel habit) {
    final time = habit.reminderTime?.trim() ?? '';
    return time.isEmpty ? 'Tanpa pengingat' : 'Pukul $time';
  }

  /// Yang punya pengingat lebih dulu, urut jam.
  static int _byReminder(HabitModel a, HabitModel b) {
    String key(HabitModel h) {
      final time = h.reminderTime?.trim() ?? '';
      return time.isEmpty ? '99' : time;
    }

    return key(a).compareTo(key(b));
  }

  /// "Senin", "Senin dan Rabu", "Senin, Rabu, dan Jumat".
  static String _join(List<String> items) => switch (items) {
        [] => '',
        [final one] => one,
        [final a, final b] => '$a dan $b',
        _ => '${items.sublist(0, items.length - 1).join(', ')}, dan '
            '${items.last}',
      };
}
