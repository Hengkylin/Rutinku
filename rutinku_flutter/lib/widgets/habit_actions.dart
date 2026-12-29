import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/habit_notifier.dart';
import '../notifiers/today_notifier.dart';
import '../services/analytics_service.dart';
import '../theme/app_palette.dart';
import 'app_snackbar.dart';
import 'blocks/week_blocks.dart';
import 'edit_habit_bottom_sheet.dart';
import 'reflection_bottom_sheet.dart';

/// Menghapus [habit] lalu menampilkan SnackBar dengan tombol "Batal" yang
/// mengembalikannya ke posisi semula.
///
/// Semua yang dibutuhkan tombol "Batal" diambil di awal, karena layar atau
/// sheet pemanggil bisa sudah tertutup ketika tombol itu ditekan (memakai
/// `ref` saat itu melempar error dan undo tidak terjadi).
Future<void> deleteHabitWithUndo(
  BuildContext context,
  WidgetRef ref,
  HabitModel habit,
) async {
  final notifier = ref.read(habitNotifierProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  final palette = AppPalette.of(context);
  final index = ref
      .read(habitNotifierProvider)
      .value
      ?.indexWhere((h) => h.id == habit.id);

  void show(SnackBar snackBar) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(snackBar);

  try {
    await notifier.deleteHabit(habit.id);
  } catch (e) {
    show(buildAppSnackBar(palette, errorText(e), isError: true));
    return;
  }

  show(
    buildAppSnackBar(
      palette,
      '${habit.title} berhasil dihapus',
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: 'Batal',
        textColor: palette.snackAction,
        onPressed: () async {
          try {
            await notifier.restoreHabit(
              habit,
              index: index == -1 ? null : index,
            );
          } catch (e) {
            show(buildAppSnackBar(palette, errorText(e), isError: true));
          }
        },
      ),
    ),
  );
}

/// Menu kartu rutinitas (ketuk atau tekan lama): balok 7 hari terakhir, foto
/// momen, refleksi, edit, hapus.
Future<void> showHabitMenu(
  BuildContext context,
  WidgetRef ref,
  HabitModel habit, {
  required VoidCallback onCaptureMoment,
}) {
  final palette = AppPalette.of(context);
  final today = ref.read(todayProvider);
  final week = AnalyticsService([habit], now: today).weekTally(0);
  final hasPhoto = habit.getRecordOn(today)?.momentImagePath != null;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    // Isinya lebih tinggi dari setengah layar di HP kecil atau mendatar.
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (sheetContext) {
      final text = Theme.of(sheetContext).textTheme;
      void run(VoidCallback action) {
        Navigator.pop(sheetContext);
        action();
      }

      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Semantics(
                  header: true,
                  child: Text(habit.title, style: text.titleLarge),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    WeekBlocks(habit: habit, today: today),
                    // Kalimat yang sama sudah dibacakan dari baloknya.
                    ExcludeSemantics(
                      child: Text(
                        week.scheduled == 0
                            ? 'Tidak ada jadwal 7 hari terakhir'
                            : '${week.done} dari ${week.scheduled} jadwal '
                                'selesai, 7 hari terakhir',
                        key: Key('habit_week_${habit.id}'),
                        style: text.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              ListTile(
                key: Key('habit_camera_${habit.id}'),
                leading: Icon(
                  hasPhoto ? Icons.camera_alt : Icons.camera_alt_outlined,
                ),
                title: const Text('Abadikan Momen'),
                subtitle: Text(
                  hasPhoto
                      ? 'Foto hari ini sudah ada. Ambil lagi untuk mengganti'
                      : 'Simpan foto untuk hari ini',
                ),
                onTap: () => run(onCaptureMoment),
              ),
              ListTile(
                leading: const Icon(Icons.rate_review_outlined),
                title: const Text('Catat Refleksi / Status'),
                subtitle: const Text(
                  'Tulis suasana hati, lewati, atau liburkan hari ini',
                ),
                onTap: () => run(
                  () => ReflectionBottomSheet.show(
                    context,
                    habit,
                    ref.read(todayProvider),
                  ),
                ),
              ),
              ListTile(
                key: Key('habit_edit_${habit.id}'),
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit Kebiasaan'),
                subtitle: const Text('Nama, jadwal, target, dan pengingat'),
                onTap: () =>
                    run(() => EditHabitBottomSheet.show(context, habit)),
              ),
              ListTile(
                iconColor: palette.danger,
                textColor: palette.danger,
                leading: const Icon(Icons.delete_outline),
                title: Text(
                  'Hapus Kebiasaan',
                  style: TextStyle(color: palette.danger),
                ),
                onTap: () =>
                    run(() => deleteHabitWithUndo(context, ref, habit)),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}
