import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/habit_model.dart';
import '../services/notification_service.dart';

class HabitRepository {
  // Kunci utama untuk menyimpan data di memori lokal (Storage)
  static const String storageKey = 'rutinku_habits';
  static const String _storageKey = storageKey;

  final NotificationService _notificationService;
  final DateTime Function() _clock;

  HabitRepository({
    NotificationService? notificationService,
    DateTime Function()? clock,
  })  : _notificationService = notificationService ?? NotificationService(),
        _clock = clock ?? DateTime.now;

  /// Antrian operasi tulis bersama (issue #6).
  ///
  /// Setiap operasi tulis membaca SELURUH daftar dari SharedPreferences,
  /// mengubah satu habit, lalu menulis ulang seluruh daftar. Tanpa antrian,
  /// dua operasi yang berjalan bersamaan (mis. mencentang dua rutinitas
  /// dengan cepat) membaca data lama yang sama dan tulisan terakhir menimpa
  /// yang pertama, sehingga centang yang sudah tampil di layar hilang setelah
  /// aplikasi ditutup paksa.
  ///
  /// Antrian sengaja per instance (bukan static): aplikasi hanya memakai satu
  /// instance lewat `habitRepositoryProvider`, dan antrian static yang
  /// dibagi lintas zona (mis. `tester.runAsync` vs FakeAsync di widget test)
  /// bisa menunggu Future yang tidak pernah selesai di zona lain.
  Future<void> _writeQueue = Future<void>.value();

  /// Menjalankan [action] setelah semua operasi tulis sebelumnya selesai.
  /// Error tetap diteruskan ke pemanggil tanpa menghentikan antrian.
  Future<T> _locked<T>(Future<T> Function() action) {
    final result = _writeQueue.then((_) => action());
    _writeQueue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// ID dasar notifikasi (28 bit) sebuah rutinitas: FNV-1a dari [habitId].
  ///
  /// Bukan `String.hashCode`, karena Dart tidak menjamin nilainya sama di versi
  /// berikutnya. Kalau rumus ini diubah, alarm dengan ID lama hanya hilang
  /// lewat [refreshReminders].
  static int notificationBaseId(String habitId) {
    var hash = 0x811C9DC5;
    for (final byte in utf8.encode(habitId)) {
      hash = ((hash ^ byte) * 0x01000193) & 0xFFFFFFFF;
    }
    return hash & 0x0FFFFFFF;
  }

  /// Tiga bit terakhir ID notifikasi: 0 untuk alarm harian, 1..7 untuk alarm
  /// mingguan. Keduanya tidak pernah sama dan tetap 32-bit positif.
  static int dailyNotificationId(int baseId) => baseId << 3;

  static int weeklyNotificationId(int baseId, int weekday) =>
      (baseId << 3) | weekday;

  /// Membatalkan semua pengingat sebuah rutinitas (harian + 7 mingguan).
  Future<void> _cancelAllReminders(String habitId) async {
    final base = notificationBaseId(habitId);
    await _notificationService.cancelReminder(dailyNotificationId(base));
    for (var day = 1; day <= 7; day++) {
      await _notificationService.cancelReminder(weeklyNotificationId(base, day));
    }
  }

  /// Menjadwalkan pengingat jika reminderTime tersedia (format "HH:mm").
  /// Rutinitas harian -> satu alarm harian; rutinitas dengan hari tertentu
  /// -> satu alarm mingguan per hari terjadwal (hari lain dibatalkan).
  /// Jika rutinitas hari ini sudah selesai, diliburkan, atau dilewati,
  /// pengingat hari ini tidak dibunyikan lagi (issue #7).
  Future<void> _scheduleReminderIfPresent(HabitModel habit) async {
    final reminderTime = habit.reminderTime;
    if (reminderTime != null && reminderTime.isNotEmpty) {
      final parts = reminderTime.split(':');
      if (parts.length >= 2) {
        final hour = int.tryParse(parts[0].trim());
        final minute = int.tryParse(parts[1].trim());
        if (hour != null && minute != null) {
          final base = notificationBaseId(habit.id);
          final title = 'Waktunya RutinKu: ${habit.title}';
          final body =
              'Yuk, sempatkan waktu untuk menyelesaikan rutinitas "${habit.title}"!';
          final skipToday = habit.isSettledOn(_clock());

          if (habit.isDaily) {
            for (var day = 1; day <= 7; day++) {
              await _notificationService
                  .cancelReminder(weeklyNotificationId(base, day));
            }
            await _notificationService.scheduleDailyReminder(
              id: dailyNotificationId(base),
              title: title,
              body: body,
              hour: hour,
              minute: minute,
              skipToday: skipToday,
            );
            return;
          }

          await _notificationService.cancelReminder(dailyNotificationId(base));
          for (var day = 1; day <= 7; day++) {
            final id = weeklyNotificationId(base, day);
            if (habit.scheduledDays.contains(day)) {
              await _notificationService.scheduleWeeklyReminder(
                id: id,
                title: title,
                body: body,
                weekday: day,
                hour: hour,
                minute: minute,
                skipToday: skipToday,
              );
            } else {
              await _notificationService.cancelReminder(id);
            }
          }
        }
      }
    }
  }

  /// Dipanggil setelah record suatu tanggal berubah (check-in, progres,
  /// refleksi, foto). Hanya perubahan pada HARI INI yang memengaruhi
  /// pengingat berikutnya, jadi jadwal diatur ulang hanya untuk itu.
  Future<void> _refreshReminderAfterRecordChange(
    HabitModel habit,
    DateTime date,
  ) async {
    final today = _clock();
    final isToday = date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
    if (!isToday) return;
    await _scheduleReminderIfPresent(habit);
  }

  // Fungsi internal untuk menyimpan list ke SharedPreferences
  Future<void> _saveHabitsToStorage(List<HabitModel> habits) async {
    final prefs = await SharedPreferences.getInstance();
    // Mengubah List of Object menjadi teks JSON
    final String encodedData = json.encode(
      habits.map((h) => h.toMap()).toList(),
    );
    await prefs.setString(_storageKey, encodedData);
  }

  // READ: Mengambil data dari Storage
  Future<List<HabitModel>> fetchHabits({bool forceError = false}) async {
    if (forceError) throw Exception('Koneksi terputus.');

    final prefs = await SharedPreferences.getInstance();
    final String? habitsJson = prefs.getString(_storageKey);

    if (habitsJson != null && habitsJson.isNotEmpty) {
      final List<dynamic> decodedData = json.decode(habitsJson) as List<dynamic>;
      return decodedData
          .map((item) => HabitModel.fromMap(item as Map<String, dynamic>))
          .toList();
    }
    return []; // Kembalikan list kosong jika belum ada data di HP
  }

  // CREATE: Menambah data dan langsung simpan ke Storage
  Future<void> addHabit(
    String title, {
    String? category,
    String? reminderTime,
    String? parentHabitId,
    int targetValue = 1,
    String? unit,
    List<int>? scheduledDays,
  }) {
    return _locked(() async {
      final habits = await fetchHabits();
      // ID = waktu dibuat (ms), juga dipakai AnalyticsService.trackedSince.
      // Digeser bila dua rutinitas dibuat pada milidetik yang sama.
      var createdAt = DateTime.now().millisecondsSinceEpoch;
      while (habits.any((h) => h.id == '$createdAt')) {
        createdAt++;
      }
      final newHabit = HabitModel(
        id: '$createdAt',
        title: title,
        category: category,
        reminderTime: reminderTime,
        parentHabitId: parentHabitId,
        targetValue: targetValue,
        unit: unit,
        scheduledDays: scheduledDays,
      );
      habits.add(newHabit);
      await _saveHabitsToStorage(habits);
      await _scheduleReminderIfPresent(newHabit);
    });
  }

  // UPDATE (Edit): Mengubah data form dan simpan ke Storage
  Future<void> updateHabit(
    String id,
    String title,
    String category,
    String reminderTime, {
    String? parentHabitId,
    int targetValue = 1,
    String? unit,
    List<int>? scheduledDays,
  }) {
    return _locked(() async {
      final habits = await fetchHabits();
      final index = habits.indexWhere((h) => h.id == id);
      if (index != -1) {
        final updatedHabit = habits[index].withTarget(targetValue).copyWith(
          title: title,
          category: category,
          reminderTime: reminderTime,
          parentHabitId: parentHabitId,
          clearParentHabitId: parentHabitId == null,
          unit: unit,
          clearUnit: unit == null,
          scheduledDays: scheduledDays,
        );
        habits[index] = updatedHabit;
        await _saveHabitsToStorage(habits);

        if (reminderTime.isNotEmpty) {
          await _scheduleReminderIfPresent(updatedHabit);
        } else {
          await _cancelAllReminders(id);
        }
      }
    });
  }

  // UPDATE (Gamifikasi): Mengubah status check-in dan simpan ke Storage
  Future<void> toggleCheckIn(String id, DateTime date) {
    return _locked(() async {
      final habits = await fetchHabits();
      final index = habits.indexWhere((h) => h.id == id);
      if (index == -1) return;

      habits[index] = habits[index].toggleCheckIn(date);
      await _saveHabitsToStorage(habits);
      await _refreshReminderAfterRecordChange(habits[index], date);
    });
  }

  // UPDATE (Progressive Habit): Menambah progres angka harian (+1) dan simpan ke Storage
  Future<void> incrementHabitProgress(String id, DateTime date) {
    return _locked(() async {
      final habits = await fetchHabits();
      final index = habits.indexWhere((h) => h.id == id);
      if (index == -1) return;

      habits[index] = habits[index].incrementProgress(date);
      await _saveHabitsToStorage(habits);
      await _refreshReminderAfterRecordChange(habits[index], date);
    });
  }

  // UPDATE (Progressive Habit): Mengurangi progres angka harian (-1),
  // untuk mengoreksi salah tekan [+].
  Future<void> decrementHabitProgress(String id, DateTime date) {
    return _locked(() async {
      final habits = await fetchHabits();
      final index = habits.indexWhere((h) => h.id == id);
      if (index == -1) return;

      final updated = habits[index].decrementProgress(date);
      if (identical(updated, habits[index])) return;
      habits[index] = updated;
      await _saveHabitsToStorage(habits);
      await _refreshReminderAfterRecordChange(habits[index], date);
    });
  }

  /// Mengganti SELURUH daftar dengan [habits] (data dari cloud), hanya jika
  /// isi penyimpanan masih persis [expectedJson]. `false` = data HP sudah
  /// berubah sejak dibaca (mis. pengguna baru saja mencentang) dan tidak ada
  /// yang ditimpa. Pengingat disusun ulang oleh pemanggil.
  Future<bool> replaceAll(
    List<HabitModel> habits, {
    required String? expectedJson,
  }) {
    return _locked(() async {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_storageKey) != expectedJson) return false;
      await _saveHabitsToStorage(habits);
      return true;
    });
  }

  /// Menyusun ulang SEMUA pengingat dari daftar rutinitas yang tersimpan di
  /// HP: semua alarm lama dibatalkan, lalu tiap rutinitas yang punya jam
  /// pengingat dijadwalkan lagi. Dipanggil setelah data diganti dari luar
  /// (restore cloud, berganti akun) — tanpa ini rutinitas hasil restore
  /// tidak pernah mengingatkan, sedangkan alarm rutinitas lama tetap muncul.
  Future<void> rescheduleAllReminders() => _locked(_rebuildAllReminders);

  /// Hanya dijalankan di dalam [_locked]. Data dibaca sebelum alarm dibatalkan,
  /// jadi data yang rusak tidak menghilangkan pengingat yang masih ada.
  Future<void> _rebuildAllReminders() async {
    final habits = await fetchHabits();
    await _notificationService.cancelAllReminders();
    for (final habit in habits) {
      await _scheduleReminderIfPresent(habit);
    }
  }

  /// Versi aplikasi dan zona waktu saat semua pengingat terakhir disusun.
  static const String reminderStampKey = 'rutinku_reminder_stamp';

  /// Menyusun ulang semua pengingat jika [appVersion] atau zona waktu HP
  /// berbeda dari yang terakhir. `true` = pengingat disusun ulang.
  ///
  /// Alarm bertahan di Android setelah aplikasi diperbarui, lengkap dengan ID
  /// dan zona waktu saat dibuat. Tanpa ini, alarm dari versi lama tidak bisa
  /// dibatalkan, dan pengingat 07.00 WIB berbunyi pukul 08.00 di WITA.
  Future<bool> refreshReminders(String appVersion) async {
    final zone = await _notificationService.refreshTimeZone();
    if (zone == null) return false;
    return _locked(() async {
      final prefs = await SharedPreferences.getInstance();
      final stamp = '$appVersion $zone';
      if (prefs.getString(reminderStampKey) == stamp) return false;
      await _rebuildAllReminders();
      await prefs.setString(reminderStampKey, stamp);
      return true;
    });
  }

  // UPDATE (Mood & Recovery Record): Mengubah status, mood, dan catatan refleksi
  Future<void> updateRecordDetails(
    String id,
    DateTime date, {
    String? status,
    String? mood,
    bool clearMood = false,
    String? note,
    bool clearNote = false,
    String? momentImagePath,
  }) {
    return _locked(() async {
      final habits = await fetchHabits();
      final index = habits.indexWhere((h) => h.id == id);
      if (index == -1) return;

      habits[index] = habits[index].withRecordDetails(
        date,
        status: status,
        mood: mood,
        clearMood: clearMood,
        note: note,
        clearNote: clearNote,
        momentImagePath: momentImagePath,
      );
      await _saveHabitsToStorage(habits);
      await _refreshReminderAfterRecordChange(habits[index], date);
    });
  }

  // UPDATE (Visual Habit Journal): Menyimpan path foto momen ke check-in hari ini
  Future<void> saveMomentImage(
    String id,
    DateTime date,
    String imagePath,
  ) {
    return _locked(() async {
      final habits = await fetchHabits();
      final index = habits.indexWhere((h) => h.id == id);
      if (index == -1) return;

      habits[index] = habits[index].withMomentImage(date, imagePath);
      await _saveHabitsToStorage(habits);
      await _refreshReminderAfterRecordChange(habits[index], date);
    });
  }

  // DELETE: Menghapus data dan simpan perubahan ke Storage
  Future<void> deleteHabit(String id) {
    return _locked(() async {
      final habits = await fetchHabits();
      habits.removeWhere((h) => h.id == id);
      await _saveHabitsToStorage(habits);
      await _cancelAllReminders(id);
    });
  }

  // RESTORE (Undo): Mengembalikan data yang terhapus ke Storage, pada posisi
  // semula bila [index] diberikan (default: paling bawah).
  Future<void> restoreHabit(HabitModel habit, {int? index}) {
    return _locked(() async {
      final habits = await fetchHabits();
      if (habits.any((h) => h.id == habit.id)) return;
      habits.insert((index ?? habits.length).clamp(0, habits.length), habit);
      await _saveHabitsToStorage(habits);
      await _scheduleReminderIfPresent(habit);
    });
  }
}
