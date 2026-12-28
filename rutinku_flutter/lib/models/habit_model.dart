import 'dart:convert';

import '../utils/date_id.dart';

class HabitRecord {
  final String date; // Format: yyyy-MM-dd
  final String status; // 'completed', 'skipped', 'rest', 'pending'
  final String? mood;
  final String? note;
  final String? momentImagePath;

  /// Progres angka pada tanggal ini (mis. 3 gelas). Dipakai jika
  /// `HabitModel.targetValue > 1`.
  final int currentValue;

  HabitRecord({
    required this.date,
    this.status = 'completed',
    this.mood,
    this.note,
    this.momentImagePath,
    this.currentValue = 0,
  });

  HabitRecord copyWith({
    String? date,
    String? status,
    String? mood,
    bool clearMood = false,
    String? note,
    bool clearNote = false,
    String? momentImagePath,
    bool clearMomentImagePath = false,
    int? currentValue,
  }) {
    return HabitRecord(
      date: date ?? this.date,
      status: status ?? this.status,
      mood: clearMood ? null : (mood ?? this.mood),
      note: clearNote ? null : (note ?? this.note),
      momentImagePath: clearMomentImagePath
          ? null
          : (momentImagePath ?? this.momentImagePath),
      currentValue: currentValue ?? this.currentValue,
    );
  }

  Map<String, dynamic> toMap() => {
    'date': date,
    'status': status,
    'mood': mood,
    'note': note,
    'momentImagePath': momentImagePath,
    'currentValue': currentValue,
  };

  factory HabitRecord.fromMap(Map<String, dynamic> map) => HabitRecord(
    date: map['date'] ?? '',
    status: map['status'] ?? 'completed',
    mood: map['mood'] as String?,
    note: map['note'] as String?,
    momentImagePath: map['momentImagePath'] as String?,
    // Data JSON lama belum punya field ini.
    currentValue: (map['currentValue'] as num?)?.toInt() ?? 0,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HabitRecord &&
          runtimeType == other.runtimeType &&
          date == other.date &&
          status == other.status &&
          mood == other.mood &&
          note == other.note &&
          momentImagePath == other.momentImagePath &&
          currentValue == other.currentValue;

  @override
  int get hashCode =>
      date.hashCode ^
      status.hashCode ^
      mood.hashCode ^
      note.hashCode ^
      momentImagePath.hashCode ^
      currentValue.hashCode;
}

class HabitModel {
  final String id;
  final String title;
  final List<HabitRecord> records;
  final String? parentHabitId;
  final String? category;
  final String? reminderTime;

  /// Target angka harian. `1` = kebiasaan biasa (cukup check-in sekali).
  final int targetValue;

  /// Satuan target, mis. "gelas", "menit", "halaman".
  final String? unit;

  /// Hari yang dijadwalkan, memakai `DateTime.weekday` (1 = Senin ...
  /// 7 = Minggu), terurut tanpa duplikat. List KOSONG = setiap hari (default,
  /// juga untuk data/backup lama yang belum punya field ini).
  final List<int> scheduledDays;

  /// Nama hari singkat sesuai `DateTime.weekday` (indeks 0 = Senin).
  static const List<String> dayShortNames = DateId.daysShort;

  HabitModel({
    required this.id,
    required this.title,
    this.records = const [],
    this.parentHabitId,
    this.category,
    this.reminderTime,
    this.targetValue = 1,
    this.unit,
    List<int>? scheduledDays,
  }) : scheduledDays = normalizeScheduledDays(scheduledDays);

  /// Merapikan pilihan hari: hanya 1..7, tanpa duplikat, terurut. Semua
  /// 7 hari (atau tidak ada pilihan) disimpan sebagai list kosong = harian.
  static List<int> normalizeScheduledDays(Iterable<int>? days) {
    final set = (days ?? const <int>[]).where((d) => d >= 1 && d <= 7).toSet();
    if (set.length == 7) return const [];
    return List.unmodifiable(set.toList()..sort());
  }

  /// `true` jika rutinitas dijadwalkan setiap hari.
  bool get isDaily => scheduledDays.isEmpty;

  /// Apakah rutinitas dijadwalkan pada tanggal [date].
  bool isScheduledOn(DateTime date) =>
      isDaily || scheduledDays.contains(date.weekday);

  /// Label jadwal ringkas untuk UI: "Setiap hari", "Hari kerja",
  /// "Akhir pekan", rentang untuk 3+ hari berurutan ("Sen–Sab",
  /// "Sen–Rab, Jum"), selain itu daftar hari ("Sen, Rab, Jum").
  String get scheduleLabel => scheduleLabelFor(scheduledDays);

  static String scheduleLabelFor(List<int> days) {
    final normalized = normalizeScheduledDays(days);
    if (normalized.isEmpty) return 'Setiap hari';
    final key = normalized.join(',');
    if (key == '1,2,3,4,5') return 'Hari kerja';
    if (key == '6,7') return 'Akhir pekan';

    final parts = <String>[];
    var start = 0;
    for (var i = 1; i <= normalized.length; i++) {
      final runEnds =
          i == normalized.length || normalized[i] != normalized[i - 1] + 1;
      if (!runEnds) continue;
      final run = normalized.sublist(start, i);
      if (run.length >= 3) {
        parts.add('${dayShortNames[run.first - 1]}–${dayShortNames[run.last - 1]}');
      } else {
        parts.addAll(run.map((d) => dayShortNames[d - 1]));
      }
      start = i;
    }
    return parts.join(', ');
  }

  static String _dateKey(DateTime date) => DateId.key(date);

  /// Progres untuk ditampilkan, mis. "3 dari 8 gelas".
  String progressText(int value) =>
      '$value dari $targetValue${unit == null ? '' : ' $unit'}';

  /// Selesai jika: target 1 → status record 'completed';
  /// target > 1 → `currentValue` record sudah mencapai target.
  bool isCompletedOn(DateTime date) {
    final record = getRecordOn(date);
    if (record == null) return false;
    if (targetValue <= 1) return record.status == 'completed';
    return record.currentValue >= targetValue;
  }

  bool isRestOn(DateTime date) => getRecordOn(date)?.status == 'rest';

  /// Sudah diputuskan pada [date]: selesai, diliburkan, atau dilewati.
  /// Tidak ada lagi yang perlu diingatkan untuk hari itu.
  bool isSettledOn(DateTime date) =>
      isCompletedOn(date) ||
      const {'rest', 'skipped'}.contains(getRecordOn(date)?.status);

  HabitRecord? getRecordOn(DateTime date) {
    final dateStr = _dateKey(date);
    for (final r in records) {
      if (r.date == dateStr) return r;
    }
    return null;
  }

  HabitRecord? get todayRecord => getRecordOn(DateTime.now());

  bool get isCompletedToday => isCompletedOn(DateTime.now());

  /// Mengembalikan salinan habit dengan progres tanggal [date] bertambah 1.
  /// Record baru dibuat berstatus 'pending'; status otomatis menjadi
  /// 'completed' begitu `currentValue >= targetValue`.
  /// Dipakai bersama oleh notifier (optimistic UI) dan repository (persisten).
  HabitModel incrementProgress(DateTime date) {
    final dateStr = _dateKey(date);
    final updatedRecords = List<HabitRecord>.from(records);
    final index = updatedRecords.indexWhere((r) => r.date == dateStr);

    var record = index == -1
        ? HabitRecord(date: dateStr, status: 'pending', currentValue: 1)
        : updatedRecords[index].copyWith(
            currentValue: updatedRecords[index].currentValue + 1,
          );
    if (record.currentValue >= targetValue) {
      record = record.copyWith(status: 'completed');
    }

    if (index == -1) {
      updatedRecords.add(record);
    } else {
      updatedRecords[index] = record;
    }
    return copyWith(records: updatedRecords);
  }

  /// Mengembalikan salinan habit dengan progres tanggal [date] berkurang 1,
  /// untuk mengoreksi tombol [+] yang tertekan tidak sengaja. Progres tidak
  /// pernah di bawah 0; jika turun di bawah target, status 'completed'
  /// kembali menjadi 'pending' (streak & pengingat ikut menyesuaikan).
  /// Tanpa progres pada tanggal itu, habit dikembalikan apa adanya
  /// (`identical`). Dipakai bersama oleh notifier dan repository.
  HabitModel decrementProgress(DateTime date) {
    final dateStr = _dateKey(date);
    final index = records.indexWhere((r) => r.date == dateStr);
    if (index == -1 || records[index].currentValue <= 0) return this;

    var record = records[index].copyWith(
      currentValue: records[index].currentValue - 1,
    );
    if (record.currentValue < targetValue && record.status == 'completed') {
      record = record.copyWith(status: 'pending');
    }
    final updatedRecords = List<HabitRecord>.from(records);
    updatedRecords[index] = record;
    return copyWith(records: updatedRecords);
  }

  /// Mengembalikan salinan habit dengan status check-in tanggal [date]
  /// dibalik (completed <-> pending) via `copyWith`, sehingga `currentValue`,
  /// mood, catatan, dan foto tetap utuh.
  /// Habit progresif (`targetValue > 1`) tidak bisa ditandai 'completed'
  /// sebelum `currentValue` mencapai target; dalam kasus itu habit
  /// dikembalikan tanpa perubahan.
  /// Dipakai bersama oleh notifier (optimistic UI) dan repository (persisten).
  HabitModel toggleCheckIn(DateTime date) {
    final dateStr = _dateKey(date);
    final updatedRecords = List<HabitRecord>.from(records);
    final index = updatedRecords.indexWhere((r) => r.date == dateStr);
    final existing = index == -1 ? null : updatedRecords[index];

    if (existing?.status == 'completed') {
      updatedRecords[index] = existing!.copyWith(status: 'pending');
      return copyWith(records: updatedRecords);
    }

    final reachedTarget =
        targetValue <= 1 || (existing?.currentValue ?? 0) >= targetValue;
    if (!reachedTarget) return this;

    if (existing == null) {
      updatedRecords.add(HabitRecord(date: dateStr, status: 'completed'));
    } else {
      updatedRecords[index] = existing.copyWith(status: 'completed');
    }
    return copyWith(records: updatedRecords);
  }

  /// Mengembalikan salinan habit dengan detail record tanggal [date] diubah
  /// (refleksi: status, mood, catatan, foto). Argumen `null` = biarkan apa
  /// adanya; pakai [clearMood] / [clearNote] untuk mengosongkan.
  /// Status 'completed' pada habit progresif ikut mengisi `currentValue`
  /// sampai target, karena "selesai" dihitung dari angka itu.
  /// Dipakai bersama oleh notifier (optimistic UI) dan repository (persisten).
  HabitModel withRecordDetails(
    DateTime date, {
    String? status,
    String? mood,
    bool clearMood = false,
    String? note,
    bool clearNote = false,
    String? momentImagePath,
  }) {
    final dateStr = _dateKey(date);
    final updatedRecords = List<HabitRecord>.from(records);
    final index = updatedRecords.indexWhere((r) => r.date == dateStr);

    var record = index == -1
        ? HabitRecord(
            date: dateStr,
            status: status ?? 'completed',
            mood: mood,
            note: note,
            momentImagePath: momentImagePath,
          )
        : updatedRecords[index].copyWith(
            status: status,
            mood: mood,
            clearMood: clearMood,
            note: note,
            clearNote: clearNote,
            momentImagePath: momentImagePath,
          );
    if (status == 'completed' &&
        targetValue > 1 &&
        record.currentValue < targetValue) {
      record = record.copyWith(currentValue: targetValue);
    } else if (status != null &&
        status != 'completed' &&
        targetValue > 1 &&
        record.currentValue >= targetValue) {
      // Sebaliknya: dibatalkan, dilewati, atau diliburkan setelah target
      // tercapai. Tanpa ini rutinitas tetap terhitung selesai.
      record = record.copyWith(currentValue: 0);
    }

    if (index == -1) {
      updatedRecords.add(record);
    } else {
      updatedRecords[index] = record;
    }
    return copyWith(records: updatedRecords);
  }

  /// Mengembalikan salinan habit dengan foto momen pada tanggal [date].
  /// Untuk habit biasa foto sekaligus menandai selesai. Habit progresif yang
  /// belum mencapai target tetap 'pending': foto bukan progres.
  /// Dipakai bersama oleh notifier (optimistic UI) dan repository (persisten).
  HabitModel withMomentImage(DateTime date, String imagePath) {
    final value = getRecordOn(date)?.currentValue ?? 0;
    final done = targetValue <= 1 || value >= targetValue;
    return withRecordDetails(
      date,
      status: done ? 'completed' : (getRecordOn(date)?.status ?? 'pending'),
      momentImagePath: imagePath,
    );
  }

  /// Mengembalikan salinan habit dengan target harian [target].
  ///
  /// Check-in biasa (target 1) tidak menyimpan angka, sedangkan target > 1
  /// menilai "selesai" dari angka. Saat kebiasaan biasa diberi target angka,
  /// hari yang sudah dicentang diisi penuh sampai target baru agar tetap
  /// selesai (streak & analitik tidak jatuh ke 0). Antar target angka (mis. 4
  /// menjadi 8) angka yang tercatat dibiarkan dan dinilai dengan target baru.
  HabitModel withTarget(int target) {
    if (targetValue > 1 || target <= 1) return copyWith(targetValue: target);
    return copyWith(
      targetValue: target,
      records: [
        for (final r in records)
          r.status == 'completed' && r.currentValue < target
              ? r.copyWith(currentValue: target)
              : r,
      ],
    );
  }

  int get streakCount => streakCountOn(DateTime.now());

  /// Streak dihitung mundur dari tanggal [date] (bukan selalu hari ini),
  /// agar bisa dipakai analitik dengan tanggal acuan tetap.
  int streakCountOn(DateTime date) {
    int streak = 0;
    DateTime checkDate = date;
    // Jika hari ini belum selesai atau sedang libur, toleransi mundur mulai dari kemarin
    if (!isCompletedOn(checkDate)) {
      checkDate = DateId.shift(checkDate, -1);
    }
    // Hitung mundur terus: selesai -> streak++; libur (rest) atau hari yang
    // tidak dijadwalkan -> jembatani tanpa memutus streak. Jadwal tidak
    // pernah kosong (kosong = harian), jadi loop pasti berhenti di hari
    // terjadwal yang tidak selesai; batas 3660 hanya pengaman.
    for (var guard = 0; guard < 3660; guard++) {
      final done = isCompletedOn(checkDate);
      if (!done && !isRestOn(checkDate) && isScheduledOn(checkDate)) break;
      if (done) streak++;
      checkDate = DateId.shift(checkDate, -1);
    }
    return streak;
  }

  double get weeklyProgress => weeklyProgressOn(DateTime.now());

  /// Persentase hari selesai dalam 7 hari terakhir dihitung mundur dari
  /// [date] (bukan selalu `DateTime.now()`), agar UI bisa memakai tanggal
  /// dari `todayProvider`.
  /// Hanya hari yang dijadwalkan yang dihitung (mis. jadwal Sen/Rab/Jum ->
  /// pembagi 3, bukan 7).
  double weeklyProgressOn(DateTime date) {
    int scheduled = 0;
    int completedDays = 0;
    for (int i = 0; i < 7; i++) {
      final day = DateId.shift(date, -i);
      if (!isScheduledOn(day)) continue;
      scheduled++;
      if (isCompletedOn(day)) completedDays++;
    }
    if (scheduled == 0) return 0;
    return completedDays / scheduled; // 0.0 hingga 1.0
  }

  HabitModel copyWith({
    String? id,
    String? title,
    List<HabitRecord>? records,
    String? parentHabitId,
    bool clearParentHabitId = false,
    String? category,
    String? reminderTime,
    int? targetValue,
    String? unit,
    bool clearUnit = false,
    List<int>? scheduledDays,
  }) {
    return HabitModel(
      id: id ?? this.id,
      title: title ?? this.title,
      records: records ?? this.records,
      parentHabitId: clearParentHabitId
          ? null
          : (parentHabitId ?? this.parentHabitId),
      category: category ?? this.category,
      reminderTime: reminderTime ?? this.reminderTime,
      targetValue: targetValue ?? this.targetValue,
      unit: clearUnit ? null : (unit ?? this.unit),
      scheduledDays: scheduledDays ?? this.scheduledDays,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'records': records.map((r) => r.toMap()).toList(),
      'parentHabitId': parentHabitId,
      'category': category,
      'reminderTime': reminderTime,
      'targetValue': targetValue,
      'unit': unit,
      'scheduledDays': scheduledDays,
    };
  }

  factory HabitModel.fromMap(Map<String, dynamic> map) {
    return HabitModel(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      records:
          (map['records'] as List<dynamic>?)
              ?.map((e) => HabitRecord.fromMap(e as Map<String, dynamic>))
              .toList() ??
          (map['completedDates'] as List<dynamic>?)
              ?.map((e) => HabitRecord(date: e.toString(), status: 'completed'))
              .toList() ??
          [],
      parentHabitId: map['parentHabitId'] as String?,
      category: map['category'] as String?,
      reminderTime: map['reminderTime'] as String?,
      // Fallback untuk data JSON lama yang belum memiliki field ini.
      targetValue: (map['targetValue'] as num?)?.toInt() ?? 1,
      unit: map['unit'] as String?,
      // Data/backup lama tanpa field ini -> harian.
      scheduledDays: (map['scheduledDays'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList(),
    );
  }

  String toJson() => json.encode(toMap());

  factory HabitModel.fromJson(String source) =>
      HabitModel.fromMap(json.decode(source) as Map<String, dynamic>);
}