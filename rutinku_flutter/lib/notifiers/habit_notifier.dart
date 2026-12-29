import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../repositories/habit_repository.dart';
import '../services/app_logger.dart';
import '../utils/validators.dart';
import 'update_notifier.dart';

final habitRepositoryProvider = Provider<HabitRepository>((ref) {
  return HabitRepository();
});

/// Menyusun ulang semua pengingat dari data rutinitas di HP. Dipakai setelah
/// data diganti dari luar (restore cloud, berganti akun). Bisa diganti di tes.
final reminderResyncProvider = Provider<Future<void> Function()>(
  (ref) => ref.read(habitRepositoryProvider).rescheduleAllReminders,
);

/// Menyusun ulang pengingat bila aplikasi baru diperbarui atau HP pindah zona
/// waktu. Dipanggil setiap aplikasi dibuka dan tidak pernah melempar error:
/// yang gagal dicoba lagi saat aplikasi dibuka berikutnya.
final reminderRefreshProvider = Provider<Future<void> Function()>((ref) {
  final log = AppLogger.get('pengingat');
  return () async {
    try {
      final version = await ref.read(appUpdaterProvider).installedVersion();
      final rebuilt =
          await ref.read(habitRepositoryProvider).refreshReminders('$version');
      if (rebuilt) log.info('Semua pengingat disusun ulang untuk $version');
    } catch (e, s) {
      log.warning('Gagal menyesuaikan pengingat', e, s);
    }
  };
});

final habitNotifierProvider =
    AsyncNotifierProvider<HabitNotifier, List<HabitModel>>(() {
      return HabitNotifier();
    });

class HabitNotifier extends AsyncNotifier<List<HabitModel>> {
  static final _log = AppLogger.get('habit');

  // Bukan `final`: Riverpod memakai ulang instance notifier saat provider
  // di-invalidate (restore), sehingga build() mengisi field ini lagi.
  late HabitRepository _repository;

  /// Membaca data dari repository; error asli dicatat ke log sebelum
  /// diteruskan (UI menampilkan state error).
  Future<List<HabitModel>> _fetchHabits() async {
    try {
      return await _repository.fetchHabits();
    } catch (e, s) {
      _log.severe('Gagal memuat rutinitas', e, s);
      rethrow;
    }
  }

  /// Pengaman lapisan state: menolak nama kebiasaan kosong/tak terlihat
  /// walaupun pemanggil melewati validasi form (issue #5).
  void _ensureValidTitle(String title) {
    final error = Validators.validateHabitTitle(title);
    if (error == null) return;
    _log.warning('Menolak menyimpan rutinitas: $error');
    throw Exception(error);
  }

  /// Operasi tulis yang belum selesai.
  int _writes = 0;

  /// Bertambah setiap kali isi layar mulai berubah (operasi tulis baru atau
  /// daftar dimuat ulang), untuk tahu apakah ada perubahan lain di antaranya.
  int _version = 0;

  /// Layar perlu dibaca ulang dari penyimpanan begitu semua operasi selesai.
  bool _stale = false;

  /// Menjalankan satu operasi tulis [persist]. [optimistic] langsung tampil
  /// di layar; tanpa itu daftar dibaca ulang setelah tersimpan.
  ///
  /// Bila gagal, hanya operasi ini yang dibatalkan. Operasi lain bisa berjalan
  /// bersamaan (mis. mencentang dua rutinitas dengan cepat), jadi mengembalikan
  /// daftar lama akan menghapus centang yang berhasil dari layar, dan ketukan
  /// berikutnya justru membatalkannya di penyimpanan. Dalam keadaan itu layar
  /// dibaca ulang dari penyimpanan.
  Future<void> _write(
    Future<void> Function() persist,
    String failMessage, {
    List<HabitModel>? optimistic,
    bool reload = false,
  }) async {
    final previousState = state;
    final version = ++_version;
    if (optimistic != null) state = AsyncValue.data(optimistic);
    _writes++;
    try {
      await persist();
      if (reload) _stale = true;
    } catch (e, s) {
      if (version == _version) {
        state = previousState;
      } else {
        _stale = true;
      }
      _fail(failMessage, e, s);
    } finally {
      _writes--;
      await _reloadIfStale();
    }
  }

  /// Menyamakan layar dengan penyimpanan. Menunggu operasi terakhir selesai,
  /// dan mengulang bila ada ketukan baru selama membaca.
  Future<void> _reloadIfStale() async {
    while (_stale && _writes == 0) {
      _stale = false;
      final version = _version;
      final stored = await AsyncValue.guard(_fetchHabits);
      if (!ref.mounted) return;
      if (version == _version) {
        state = stored;
      } else {
        _stale = true;
      }
    }
  }

  /// Mengubah satu rutinitas: langsung di layar, lalu disimpan. [change] harus
  /// memakai method `HabitModel` yang sama dengan yang dipakai repository.
  /// Tidak ada yang disimpan bila [change] mengembalikan rutinitas apa adanya.
  Future<void> _changeHabit(
    String id,
    HabitModel Function(HabitModel habit) change,
    Future<void> Function() persist,
    String failMessage,
  ) async {
    final currentList = state.value;
    if (currentList == null) return;

    final index = currentList.indexWhere((h) => h.id == id);
    if (index == -1) return;

    final updated = change(currentList[index]);
    if (identical(updated, currentList[index])) return;

    await _write(
      persist,
      failMessage,
      optimistic: List<HabitModel>.from(currentList)..[index] = updated,
    );
  }

  /// Mencatat error asli ke log, lalu melempar [message] yang ramah pengguna.
  Never _fail(String message, Object error, StackTrace stackTrace) {
    _log.severe(message, error, stackTrace);
    throw Exception(message);
  }

  @override
  Future<List<HabitModel>> build() async {
    _repository = ref.read(habitRepositoryProvider);
    // Dimuat ulang (mis. setelah restore) saat masih ada operasi tulis: daftar
    // yang dibaca sekarang belum tentu memuat hasilnya.
    _version++;
    if (_writes > 0) _stale = true;
    return _fetchHabits();
  }

  Future<void> retryFetch() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchHabits());
  }

  // Tambah, ubah, hapus, dan undo sengaja tidak memasang state loading:
  // daftar yang sudah tampil tetap di layar (tombol Simpan punya indikator
  // sendiri), sehingga posisi gulir dan animasi tidak mulai dari nol.

  Future<void> addHabit(
    String title, {
    String? category,
    String? reminderTime,
    String? parentHabitId,
    int targetValue = 1,
    String? unit,
    List<int>? scheduledDays,
  }) async {
    _ensureValidTitle(title);
    await _write(
      () => _repository.addHabit(
        Validators.normalizeHabitTitle(title),
        category: category,
        reminderTime: reminderTime,
        parentHabitId: parentHabitId,
        targetValue: targetValue,
        unit: unit,
        scheduledDays: scheduledDays,
      ),
      'Gagal menyimpan rutinitas',
      reload: true,
    );
  }

  // FITUR: Edit
  Future<void> updateHabit(
    String id,
    String newTitle,
    String newCategory,
    String newReminder, {
    String? parentHabitId,
    int targetValue = 1,
    String? unit,
    List<int>? scheduledDays,
  }) async {
    _ensureValidTitle(newTitle);
    await _write(
      () => _repository.updateHabit(
        id,
        Validators.normalizeHabitTitle(newTitle),
        newCategory,
        newReminder,
        parentHabitId: parentHabitId,
        targetValue: targetValue,
        unit: unit,
        scheduledDays: scheduledDays,
      ),
      'Gagal memperbarui rutinitas',
      reload: true,
    );
  }

  // FITUR BARU: Toggle Check-in
  Future<void> toggleCheckIn(String id, DateTime date) => _changeHabit(
        id,
        (habit) => habit.toggleCheckIn(date),
        () => _repository.toggleCheckIn(id, date),
        'Gagal menyimpan check-in. Coba lagi.',
      );

  // FITUR: Progressive Habit Tracking (+1 progres angka harian)
  Future<void> incrementHabitProgress(String id, DateTime date) =>
      _changeHabit(
        id,
        (habit) => habit.incrementProgress(date),
        () => _repository.incrementHabitProgress(id, date),
        'Gagal memperbarui progres rutinitas',
      );

  // FITUR: Koreksi progres (-1) untuk salah tekan [+]
  Future<void> decrementHabitProgress(String id, DateTime date) =>
      _changeHabit(
        id,
        (habit) => habit.decrementProgress(date),
        () => _repository.decrementHabitProgress(id, date),
        'Gagal memperbarui progres rutinitas',
      );

  // FITUR: Update Detail Catatan / Status Jurnal (Mood & Recovery)
  Future<void> updateHabitRecord(
    String id,
    DateTime date, {
    String? status,
    String? mood,
    bool clearMood = false,
    String? note,
    bool clearNote = false,
    String? momentImagePath,
  }) =>
      _changeHabit(
        id,
        (habit) => habit.withRecordDetails(
          date,
          status: status,
          mood: mood,
          clearMood: clearMood,
          note: note,
          clearNote: clearNote,
          momentImagePath: momentImagePath,
        ),
        () => _repository.updateRecordDetails(
          id,
          date,
          status: status,
          mood: mood,
          clearMood: clearMood,
          note: note,
          clearNote: clearNote,
          momentImagePath: momentImagePath,
        ),
        'Gagal memperbarui catatan refleksi',
      );

  // FITUR: Abadikan Momen (Visual Habit Journal)
  Future<void> saveMomentImage(String id, String imagePath, DateTime date) =>
      _changeHabit(
        id,
        (habit) => habit.withMomentImage(date, imagePath),
        () => _repository.saveMomentImage(id, date, imagePath),
        'Gagal menyimpan foto momen',
      );

  // FITUR BARU: Hapus (langsung hilang dari layar, kembali jika gagal)
  Future<void> deleteHabit(String id) => _write(
        () => _repository.deleteHabit(id),
        'Gagal menghapus rutinitas',
        optimistic: state.value?.where((h) => h.id != id).toList(),
        reload: true,
      );

  // FITUR BARU: Undo / Restore, ke posisi semula bila [index] diberikan
  Future<void> restoreHabit(HabitModel habit, {int? index}) => _write(
        () => _repository.restoreHabit(habit, index: index),
        'Gagal mengembalikan rutinitas',
        reload: true,
      );
}
