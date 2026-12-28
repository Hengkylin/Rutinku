import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/habit_notifier.dart';
import '../notifiers/today_notifier.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../utils/habit_icon.dart';
import '../utils/mood.dart';
import 'app_snackbar.dart';
import 'blocks/block_check_button.dart';
import 'blocks/block_figure.dart';
import 'blocks/week_blocks.dart';
import 'edit_habit_bottom_sheet.dart';

/// Kartu satu rutinitas di Dashboard. Baris atas menjawab "apa dan kapan"
/// dengan tombol balok untuk menyelesaikannya; baris bawah menjawab
/// "bagaimana seminggu ini" dengan balok 7 hari dan hari beruntun.
class HabitCard extends ConsumerWidget {
  final HabitModel habit;
  final String? parentName;
  final VoidCallback onToggle;
  final VoidCallback onOpenMenu;
  final VoidCallback? onCaptureMoment;

  const HabitCard({
    super.key,
    required this.habit,
    this.parentName,
    required this.onToggle,
    required this.onOpenMenu,
    this.onCaptureMoment,
  });

  /// Jarak antar kartu di daftar.
  static const double gap = 10;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    // Semua status "hari ini" memakai todayProvider agar kartu ikut berganti
    // hari saat lewat 00:00 / aplikasi dibuka kembali (issue #4).
    final today = ref.watch(todayProvider);
    final record = habit.getRecordOn(today);
    final isCompleted = habit.isCompletedOn(today);
    final isSkipped = !isCompleted && record?.status == 'skipped';
    final isRest = !isCompleted && record?.status == 'rest';
    // Rutinitas berjadwal (mis. Sen/Rab/Jum) yang tidak dijadwalkan hari ini.
    final isOffToday = !habit.isScheduledOn(today) && !isCompleted;
    final streak = habit.streakCountOn(today);

    return Padding(
      padding: const EdgeInsets.only(bottom: gap),
      child: Material(
        // Rutinitas yang tidak perlu dikerjakan hari ini menyatu dengan latar.
        color: isRest || isSkipped || isOffToday ? p.background : p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: p.outline),
        ),
        clipBehavior: Clip.antiAlias,
        // Ketuk atau tahan lama untuk membuka menu. InkWell juga bisa dicapai
        // dengan Tab lalu Enter, tidak seperti tekan lama saja.
        child: InkWell(
          onTap: onOpenMenu,
          onLongPress: onOpenMenu,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        habitIconFor(habit.title, habit.category),
                        size: 24,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            habit.title,
                            style: text.titleMedium,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (parentName != null && parentName!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                'Sesudah: $parentName',
                                style: text.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          const SizedBox(height: 6),
                          _buildDetails(p, record, isOffToday, isRest, isSkipped),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (habit.targetValue > 1)
                      _buildProgressAction(context, ref, record, isCompleted)
                    else
                      BlockCheckButton(
                        tapKey: Key('habit_checkin_${habit.id}'),
                        done: isCompleted,
                        icon: isRest
                            ? Icons.hotel_outlined
                            : isSkipped
                                ? Icons.skip_next_outlined
                                : Icons.check,
                        label: isCompleted
                            ? 'Batalkan selesai "${habit.title}"'
                            : 'Tandai "${habit.title}" selesai',
                        onPressed: onToggle,
                      ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      // Wrap agar hari beruntun turun baris jika ruang sempit.
                      child: Wrap(
                        spacing: 14,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          WeekBlocks(habit: habit, today: today),
                          if (streak > 0)
                            Text.rich(
                              TextSpan(
                                text: '$streak hari',
                                style: text.labelLarge,
                                children: [
                                  TextSpan(
                                    text: ' beruntun',
                                    style: text.bodySmall,
                                  ),
                                ],
                              ),
                              key: Key('habit_streak_${habit.id}'),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: Key('habit_edit_${habit.id}'),
                      tooltip: 'Edit rutinitas',
                      icon: Icon(Icons.edit_outlined, color: p.muted, size: 20),
                      onPressed: () => EditHabitBottomSheet.show(context, habit),
                    ),
                    IconButton(
                      key: Key('habit_camera_${habit.id}'),
                      tooltip: 'Abadikan Momen',
                      icon: Icon(
                        record?.momentImagePath != null
                            ? Icons.camera_alt
                            : Icons.camera_alt_outlined,
                        color: record?.momentImagePath != null
                            ? p.ink
                            : p.muted,
                        size: 21,
                      ),
                      onPressed: onCaptureMoment,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Jam pengingat, jadwal hari, status libur/lewat, dan suasana hati hari ini.
  Widget _buildDetails(
    AppPalette p,
    HabitRecord? record,
    bool isOffToday,
    bool isRest,
    bool isSkipped,
  ) {
    // Tampilkan jam pengingat yang benar-benar dijadwalkan (issue #9).
    // Tanpa pengingat, jangan tampilkan jam palsu agar pengguna tidak
    // mengira notifikasi akan muncul.
    final reminderTime = habit.reminderTime?.trim() ?? '';
    final hasReminder = reminderTime.isNotEmpty;
    final mood = Mood.fromValue(record?.mood);
    // Nilai dari versi lama yang tidak ada di pilihan tetap ditampilkan.
    final moodText = mood?.label ?? record?.mood ?? '';
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        _Detail(
          key: Key('habit_reminder_${habit.id}'),
          icon: hasReminder
              ? Icons.notifications_outlined
              : Icons.notifications_off_outlined,
          text: hasReminder ? reminderTime : 'Tanpa pengingat',
        ),
        if (!habit.isDaily)
          _Detail(
            key: Key('habit_schedule_${habit.id}'),
            icon: Icons.event_repeat,
            text: isOffToday
                ? 'Libur hari ini · ${habit.scheduleLabel}'
                : habit.scheduleLabel,
          ),
        if (isRest)
          const _Detail(icon: Icons.hotel_outlined, text: 'Diliburkan'),
        if (isSkipped)
          _Detail(
            icon: Icons.skip_next_outlined,
            text: 'Dilewati',
            color: p.danger,
          ),
        if (moodText.isNotEmpty)
          _Detail(icon: mood?.icon ?? Icons.mood_outlined, text: moodText),
      ],
    );
  }

  /// Progres angka (mis. "3 / 8 gelas") + tombol [+] yang berbalik menjadi
  /// centang saat target tercapai.
  /// Koreksi salah tekan: ketuk centang, atau tekan lama tombol [+], untuk
  /// mengurangi progres 1.
  Widget _buildProgressAction(
    BuildContext context,
    WidgetRef ref,
    HabitRecord? record,
    bool isCompleted,
  ) {
    final current = record?.currentValue ?? 0;
    void decrement() => _decrementProgress(context, ref);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BlockCheckButton(
          tapKey: Key('habit_${isCompleted ? 'done' : 'increment'}_${habit.id}'),
          done: isCompleted,
          icon: Icons.add,
          label: isCompleted
              ? 'Kurangi progres "${habit.title}"'
              : 'Tambah progres "${habit.title}"',
          hint: isCompleted ? null : 'Tekan lama untuk mengurangi',
          onPressed:
              isCompleted ? decrement : () => _incrementProgress(context, ref),
          onLongPress: current > 0 ? decrement : null,
        ),
        // Lebar tetap + scaleDown: satuan panjang / huruf sistem besar
        // mengecilkan teks, bukan membuat kartu overflow ke kanan (P8).
        SizedBox(
          width: 76,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Semantics(
              liveRegion: true,
              child: Text(
                _progressText(current),
                key: Key('habit_progress_${habit.id}'),
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
      ],
    );
  }

  String _progressText(int value) {
    final unit = habit.unit;
    return '$value / ${habit.targetValue}${unit == null ? '' : ' $unit'}';
  }

  Future<void> _incrementProgress(BuildContext context, WidgetRef ref) async {
    final today = ref.read(todayProvider);
    try {
      await ref
          .read(habitNotifierProvider.notifier)
          .incrementHabitProgress(habit.id, today);
      if (!context.mounted) return;
      // Dialog hanya saat target tercapai. Langkah sebelumnya cukup terlihat
      // dari angka di bawah tombol, tanpa menyela pengguna.
      if (_stored(ref)?.isCompletedOn(today) ?? false) {
        await _showTargetReached(context);
      }
    } catch (e) {
      if (!context.mounted) return;
      showAppSnackBar(context, errorText(e), isError: true);
    }
  }

  /// Mengurangi progres hari ini 1 (koreksi salah tekan [+]).
  Future<void> _decrementProgress(BuildContext context, WidgetRef ref) async {
    final today = ref.read(todayProvider);
    try {
      await ref
          .read(habitNotifierProvider.notifier)
          .decrementHabitProgress(habit.id, today);
      if (!context.mounted) return;
      final value = _stored(ref)?.getRecordOn(today)?.currentValue ?? 0;
      showAppSnackBar(
        context,
        'Progres dikurangi: ${_progressText(value)}',
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      if (!context.mounted) return;
      showAppSnackBar(context, errorText(e), isError: true);
    }
  }

  /// Keadaan terbaru rutinitas ini setelah disimpan.
  HabitModel? _stored(WidgetRef ref) => ref
      .read(habitNotifierProvider)
      .value
      ?.where((h) => h.id == habit.id)
      .firstOrNull;

  Future<void> _showTargetReached(BuildContext context) {
    final unit = habit.unit == null ? '' : ' ${habit.unit}';
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const BlockFigure.steps([0.35, 0.7, 1], size: 128),
        title: const Text('Target tercapai', textAlign: TextAlign.center),
        content: Text(
          '"${habit.title}" genap ${habit.targetValue}$unit hari ini.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton(
            // dialogContext: menutup dialog ini, bukan rute di bawahnya.
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
  }
}

/// Ikon kecil + teks. Teks turun baris di kolom sempit, tidak overflow.
class _Detail extends StatelessWidget {
  const _Detail({super.key, required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effective = color ?? AppPalette.of(context).muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 15, color: effective),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: effective),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
