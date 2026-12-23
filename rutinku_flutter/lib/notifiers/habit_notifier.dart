import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../repositories/habit_repository.dart';
import '../services/app_logger.dart';
import '../utils/validators.dart';

final habitRepositoryProvider = Provider<HabitRepository>((ref) {
  return HabitRepository();
});

/// Menyusun ulang semua pengingat dari data rutinitas di HP. Dipakai setelah
/// data diganti dari luar (restore cloud, berganti akun). Bisa diganti di tes.
final reminderResyncProvider = Provider<Future<void> Function()>(
  (ref) => ref.read(habitRepositoryProvider).rescheduleAllReminders,
);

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

  /// Mengembalikan state sebelumnya, mencatat error asli ke log, lalu
  /// melempar [message] yang ramah pengguna.
  Never _fail(
    AsyncValue<List<HabitModel>> previousState,
    String message,
    Object error,
    StackTrace stackTrace,
  ) {
    state = previousState;
    _log.severe(message, error, stackTrace);
    throw Exception(message);
  }

  @override
  Future<List<HabitModel>> build() async {
    _repository = ref.read(habitRepositoryProvider);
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
    final previousState = state;
    try {
      await _repository.addHabit(
        Validators.normalizeHabitTitle(title),
        category: category,
        reminderTime: reminderTime,
        parentHabitId: parentHabitId,
        targetValue: targetValue,
        unit: unit,
        scheduledDays: scheduledDays,
      );
      state = await AsyncValue.guard(() => _fetchHabits());
    } catch (e, s) {
      _fail(previousState, 'Gagal menyimpan rutinitas', e, s);
    }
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
    final previousState = state;
    try {
      await _repository.updateHabit(
        id,
        Validators.normalizeHabitTitle(newTitle),
        newCategory,
        newReminder,
        parentHabitId: parentHabitId,
        targetValue: targetValue,
        unit: unit,
        scheduledDays: scheduledDays,
      );
      state = await AsyncValue.guard(() => _fetchHabits());
    } catch (e, s) {
      _fail(previousState, 'Gagal memperbarui rutinitas', e, s);
    }
  }

  // FITUR BARU: Toggle Check-in
  Future<void> toggleCheckIn(String id, DateTime date) async {
    final previousState = state;
    final currentList = state.value;
    if (currentList == null) return;

    final habitIndex = currentList.indexWhere((h) => h.id == id);
    if (habitIndex == -1) return;

    final currentHabit = currentList[habitIndex];
    // Logika toggle (copyWith, aturan target progresif) ada di HabitModel,
    // dipakai sama persis oleh repository saat menyimpan.
    final updatedHabit = currentHabit.toggleCheckIn(date);
    if (identical(updatedHabit, currentHabit)) return; // ditolak: target belum tercapai

    // Optimistic UI Update: perbarui state AsyncValue.data secara langsung di awal
    final updatedList = List<HabitModel>.from(currentList);
    updatedList[habitIndex] = updatedHabit;
    state = AsyncValue.data(updatedList);

    try {
      await _repository.toggleCheckIn(id, date);
    } catch (e, s) {
      // Kembalikan state sebelumnya lalu laporkan ke UI (P8: tidak gagal diam).
      _fail(previousState, 'Gagal menyimpan check-in. Coba lagi.', e, s);
    }
  }

  // FITUR: Progressive Habit Tracking (+1 progres angka harian)
  Future<void> incrementHabitProgress(String id, DateTime date) async {
    final previousState = state;
    final currentList = state.value;
    if (currentList == null) return;

    final habitIndex = currentList.indexWhere((h) => h.id == id);
    if (habitIndex == -1) return;

    // Optimistic UI Update: logika +1 & auto-complete ada di HabitModel,
    // dipakai sama persis oleh repository saat menyimpan.
    final updatedList = List<HabitModel>.from(currentList);
    updatedList[habitIndex] = currentList[habitIndex].incrementProgress(date);
    state = AsyncValue.data(updatedList);

    try {
      await _repository.incrementHabitProgress(id, date);
    } catch (e, s) {
      _fail(previousState, 'Gagal memperbarui progres rutinitas', e, s);
    }
  }

  // FITUR: Koreksi progres (-1) untuk salah tekan [+]
  Future<void> decrementHabitProgress(String id, DateTime date) async {
    final previousState = state;
    final currentList = state.value;
    if (currentList == null) return;

    final habitIndex = currentList.indexWhere((h) => h.id == id);
    if (habitIndex == -1) return;

    final current = currentList[habitIndex];
    final updated = current.decrementProgress(date);
    if (identical(updated, current)) return; // progres sudah 0

    final updatedList = List<HabitModel>.from(currentList);
    updatedList[habitIndex] = updated;
    state = AsyncValue.data(updatedList);

    try {
      await _repository.decrementHabitProgress(id, date);
    } catch (e, s) {
      _fail(previousState, 'Gagal memperbarui progres rutinitas', e, s);
    }
  }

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
  }) async {
    final previousState = state;
    final currentList = state.value;
    if (currentList == null) return;

    final habitIndex = currentList.indexWhere((h) => h.id == id);
    if (habitIndex == -1) return;

    // Optimistic UI Update: aturan record ada di HabitModel, dipakai sama
    // persis oleh repository saat menyimpan.
    final updatedList = List<HabitModel>.from(currentList);
    updatedList[habitIndex] = currentList[habitIndex].withRecordDetails(
      date,
      status: status,
      mood: mood,
      clearMood: clearMood,
      note: note,
      clearNote: clearNote,
      momentImagePath: momentImagePath,
    );
    state = AsyncValue.data(updatedList);

    try {
      await _repository.updateRecordDetails(
        id,
        date,
        status: status,
        mood: mood,
        clearMood: clearMood,
        note: note,
        clearNote: clearNote,
        momentImagePath: momentImagePath,
      );
    } catch (e, s) {
      _fail(previousState, 'Gagal memperbarui catatan refleksi', e, s);
    }
  }

  // FITUR: Abadikan Momen (Visual Habit Journal)
  Future<void> saveMomentImage(
    String id,
    String imagePath, [
    DateTime? date,
  ]) async {
    final targetDate = date ?? DateTime.now();
    final previousState = state;
    final currentList = state.value;
    if (currentList == null) return;

    final habitIndex = currentList.indexWhere((h) => h.id == id);
    if (habitIndex == -1) return;

    // Optimistic UI Update: perbarui list secara langsung di awal
    final updatedList = List<HabitModel>.from(currentList);
    updatedList[habitIndex] =
        currentList[habitIndex].withMomentImage(targetDate, imagePath);
    state = AsyncValue.data(updatedList);

    try {
      await _repository.saveMomentImage(id, targetDate, imagePath);
    } catch (e, s) {
      _fail(previousState, 'Gagal menyimpan foto momen', e, s);
    }
  }

  // FITUR BARU: Hapus (langsung hilang dari layar, kembali jika gagal)
  Future<void> deleteHabit(String id) async {
    final previousState = state;
    final currentList = state.value;
    if (currentList != null) {
      state = AsyncValue.data([
        for (final h in currentList)
          if (h.id != id) h,
      ]);
    }
    try {
      await _repository.deleteHabit(id);
      state = await AsyncValue.guard(() => _fetchHabits());
    } catch (e, s) {
      _fail(previousState, 'Gagal menghapus rutinitas', e, s);
    }
  }

  // FITUR BARU: Undo / Restore, ke posisi semula bila [index] diberikan
  Future<void> restoreHabit(HabitModel habit, {int? index}) async {
    final previousState = state;
    try {
      await _repository.restoreHabit(habit, index: index);
      state = await AsyncValue.guard(() => _fetchHabits());
    } catch (e, s) {
      _fail(previousState, 'Gagal mengembalikan rutinitas', e, s);
    }
  }
}
