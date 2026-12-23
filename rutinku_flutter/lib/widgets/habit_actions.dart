import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/habit_notifier.dart';
import '../notifiers/today_notifier.dart';
import '../theme/app_palette.dart';
import 'app_snackbar.dart';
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

/// Menu kartu rutinitas (ketuk atau tekan lama): refleksi, edit, hapus.
Future<void> showHabitMenu(
  BuildContext context,
  WidgetRef ref,
  HabitModel habit,
) {
  final palette = AppPalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (sheetContext) {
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
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  habit.title,
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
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
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit Kebiasaan'),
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
