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

/// Kartu satu rutinitas di Dashboard: ikon, nama, satu baris keterangan, dan
/// tombol balok untuk menyelesaikannya. Yang lain (balok 7 hari, foto momen,
/// refleksi, edit, hapus) ada di menu yang terbuka saat kartu diketuk, supaya
/// lebih banyak rutinitas terlihat sekaligus.
class HabitCard extends ConsumerWidget {
  final HabitModel habit;
  final String? parentName;
  final VoidCallback onToggle;
  final VoidCallback onOpenMenu;

  const HabitCard({
    super.key,
    required this.habit,
    this.parentName,
    required this.onToggle,
    required this.onOpenMenu,
  });

  /// Jarak antar kartu di daftar.
  static const double gap = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    // Semua status "hari ini" memakai todayProvider agar kartu ikut berganti
    // hari saat lewat 00:00 / aplikasi dibuka kembali (issue #4).
    final today = ref.watch(todayProvider);
    final record = habit.getRecordOn(today);
    final isCompleted = habit.isCompletedOn(today);
    final isSkipped = !isCompleted && record?.status == 'skipped';
    final isRest = !isCompleted && record?.status == 'rest';
    // Rutinitas berjadwal (mis. Sen/Rab/Jum) yang tidak dijadwalkan hari ini.
    final isOffToday = !habit.isScheduledOn(today) && !isCompleted;
    final details = _details(
      p,
      record,
      isOffToday: isOffToday,
      isRest: isRest,
      isSkipped: isSkipped,
      streak: habit.streakCountOn(today),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: gap),
      child: HabitCardFrame(
        icon: habitIconFor(habit.title, habit.category),
        title: habit.title,
        parentName: parentName,
        details: details,
        progress: habit.targetValue > 1
            ? (record?.currentValue ?? 0) / habit.targetValue
            : null,
        inactive: isRest || isSkipped || isOffToday,
        onTap: onOpenMenu,
        button: habit.targetValue > 1
            ? _buildProgressAction(context, ref, record, isCompleted)
            : BlockCheckButton(
                tapKey: Key('habit_checkin_${habit.id}'),
                done: isCompleted,
                icon: isRest
                    ? Icons.hotel_outlined
                    : isSkipped
                        ? Icons.skip_next_outlined
                        : null,
                label: isCompleted
                    ? 'Batalkan selesai "${habit.title}"'
                    : 'Tandai "${habit.title}" selesai',
                onPressed: onToggle,
              ),
      ),
    );
  }

  /// Keterangan di bawah nama. Hanya yang ada isinya: rutinitas tanpa
  /// pengingat atau tanpa hari beruntun tidak menyebutkannya.
  List<Widget> _details(
    AppPalette p,
    HabitRecord? record, {
    required bool isOffToday,
    required bool isRest,
    required bool isSkipped,
    required int streak,
  }) {
    // Jam yang benar-benar dijadwalkan (issue #9).
    final reminderTime = habit.reminderTime?.trim() ?? '';
    final mood = Mood.fromValue(record?.mood);
    // Nilai dari versi lama yang tidak ada di pilihan tetap ditampilkan.
    final moodText = mood?.label ?? record?.mood ?? '';
    return [
      if (habit.targetValue > 1)
        Semantics(
          liveRegion: true,
          child: _Detail(
            key: Key('habit_progress_${habit.id}'),
            text: habit.progressText(record?.currentValue ?? 0),
          ),
        ),
      if (isRest) const _Detail(icon: Icons.hotel_outlined, text: 'Diliburkan'),
      if (isSkipped)
        _Detail(
          icon: Icons.skip_next_outlined,
          text: 'Dilewati',
          color: p.danger,
        ),
      if (reminderTime.isNotEmpty)
        _Detail(
          key: Key('habit_reminder_${habit.id}'),
          icon: Icons.notifications_outlined,
          text: reminderTime,
        ),
      if (streak > 0)
        _Detail(
          key: Key('habit_streak_${habit.id}'),
          text: '$streak hari beruntun',
        ),
      if (!habit.isDaily)
        _Detail(
          key: Key('habit_schedule_${habit.id}'),
          icon: Icons.event_repeat,
          text: isOffToday
              ? 'Libur hari ini · ${habit.scheduleLabel}'
              : habit.scheduleLabel,
        ),
      if (moodText.isNotEmpty)
        _Detail(icon: mood?.icon ?? Icons.mood_outlined, text: moodText),
    ];
  }

  /// Tombol [+] rutinitas bertarget, yang berbalik menjadi centang saat target
  /// tercapai. Koreksi salah tekan: ketuk centang, atau tekan lama tombol [+], untuk
  /// mengurangi progres 1.
  Widget _buildProgressAction(
    BuildContext context,
    WidgetRef ref,
    HabitRecord? record,
    bool isCompleted,
  ) {
    final current = record?.currentValue ?? 0;
    void decrement() => _decrementProgress(context, ref);
    return BlockCheckButton(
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
    );
  }

  Future<void> _incrementProgress(BuildContext context, WidgetRef ref) async {
    final today = ref.read(todayProvider);
    try {
      await ref
          .read(habitNotifierProvider.notifier)
          .incrementHabitProgress(habit.id, today);
      if (!context.mounted) return;
      // Dialog hanya saat target tercapai. Langkah sebelumnya cukup terlihat
      // dari angka dan garis progres, tanpa menyela pengguna.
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
        'Progres dikurangi: ${habit.progressText(value)}',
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

/// Bentuk kartu rutinitas tanpa datanya. Dipakai [HabitCard] dan peragaan di
/// panduan awal, supaya yang dipelajari pengguna sama dengan yang ditemui.
class HabitCardFrame extends StatelessWidget {
  const HabitCardFrame({
    super.key,
    required this.icon,
    required this.title,
    required this.button,
    required this.onTap,
    this.parentName,
    this.details = const [],
    this.progress,
    this.inactive = false,
  });

  final IconData icon;
  final String title;

  /// Rutinitas yang dikerjakan sebelum ini; kosong = tidak ditautkan.
  final String? parentName;
  final List<Widget> details;

  /// Porsi target angka (0 sampai 1); `null` = tanpa garis progres.
  final double? progress;

  /// Tidak perlu dikerjakan hari ini: kartunya menyatu dengan latar.
  final bool inactive;
  final Widget button;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final after = parentName ?? '';
    return Material(
      color: inactive ? p.background : p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: p.outline),
      ),
      clipBehavior: Clip.antiAlias,
      // Ketuk atau tahan lama untuk membuka menu. InkWell juga bisa dicapai
      // dengan Tab lalu Enter, tidak seperti tekan lama saja.
      child: InkWell(
        onTap: onTap,
        onLongPress: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
          child: Row(
            children: [
              Icon(icon, size: 24, color: p.ink),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: text.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (after.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Sesudah: $after',
                          style: text.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (details.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 2,
                          children: details,
                        ),
                      ),
                    if (progress != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 7),
                        child: _ProgressBar(value: progress!),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              button,
            ],
          ),
        ),
      ),
    );
  }
}

/// Porsi target hari ini; toska hanya saat penuh.
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    // Angkanya sudah dibacakan dari keterangan di atasnya.
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: value.clamp(0, 1),
          minHeight: 6,
          color: value >= 1 ? p.done : p.blockPartial,
          backgroundColor: p.sunken,
        ),
      ),
    );
  }
}

/// Ikon kecil + teks. Teks turun baris di kolom sempit, tidak overflow.
class _Detail extends StatelessWidget {
  const _Detail({super.key, this.icon, required this.text, this.color});

  final IconData? icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effective = color ?? AppPalette.of(context).muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 15, color: effective),
          ),
          const SizedBox(width: 4),
        ],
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
