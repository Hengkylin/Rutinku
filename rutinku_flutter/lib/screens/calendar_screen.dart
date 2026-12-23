import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/habit_notifier.dart';
import '../notifiers/today_notifier.dart';
import '../services/analytics_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../utils/date_id.dart';
import '../utils/habit_icon.dart';
import '../utils/mood.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/blocks/block_check_button.dart';
import '../widgets/month_grid.dart';
import '../widgets/page_parts.dart';
import '../widgets/reflection_bottom_sheet.dart';

/// Tab "Kalender": hasil per hari dan isi satu hari yang dipilih. Hari yang
/// sudah lewat masih bisa dilengkapi; hari yang belum tiba hanya menampilkan
/// jadwalnya.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _selected = ref.read(todayProvider);
  late DateTime _focused = _selected;

  /// Ringkasan per hari dihitung sekali untuk setiap perubahan data.
  List<HabitModel>? _summariesFor;
  final Map<DateTime, DaySummary> _summaries = {};

  DaySummary _summaryOf(List<HabitModel> habits, DateTime today, DateTime day) {
    if (!identical(_summariesFor, habits)) {
      _summariesFor = habits;
      _summaries.clear();
    }
    return _summaries.putIfAbsent(
      day,
      () => AnalyticsService(habits, now: today).daySummary(day),
    );
  }

  @override
  Widget build(BuildContext context) {
    final habitState = ref.watch(habitNotifierProvider);
    final today = ref.watch(todayProvider);
    // Jika pengguna sedang melihat "hari ini", pilihan ikut pindah ke hari
    // baru saat lewat 00:00 / aplikasi dibuka lagi (issue #4).
    ref.listen<DateTime>(todayProvider, (previous, next) {
      if (previous == null || _selected != previous) return;
      setState(() {
        _selected = next;
        _focused = next;
      });
    });
    final habits = habitState.value ?? const <HabitModel>[];

    return Scaffold(
      body: SafeArea(
        // Layout adaptif (P8): layar lebar (tablet / HP landscape) memakai
        // dua panel, kalender di kiri dan isi hari di kanan; layar pendek dan
        // sempit memakai tampilan satu minggu.
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 600;
            final compact = !wide && constraints.maxHeight < 560;
            const title = ScreenTitle(
              'Kalender',
              subtitle: 'Ketuk tanggal untuk melihat atau melengkapi harinya',
            );
            final calendar = Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AppPanel(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
                child: Column(
                  children: [
                    MonthGrid(
                      focused: _focused,
                      selected: _selected,
                      today: today,
                      weekOnly: compact,
                      summaryOf: (day) => _summaryOf(habits, today, day),
                      onSelected: (day) => setState(() => _selected = day),
                      onFocused: (day) => setState(() => _focused = day),
                    ),
                    const SizedBox(height: 8),
                    const _Legend(),
                  ],
                ),
              ),
            );
            final day = _buildDay(habitState, today);

            if (wide) {
              return Row(
                key: const Key('calendar_two_pane'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: (constraints.maxWidth * 0.5).clamp(300.0, 460.0),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(children: [title, calendar]),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(top: 20, bottom: 24),
                      child: day,
                    ),
                  ),
                ],
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [title, calendar, const SizedBox(height: 22), day],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDay(AsyncValue<List<HabitModel>> habitState, DateTime today) {
    return habitState.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: CircularProgressIndicator(semanticsLabel: 'Memuat riwayat'),
        ),
      ),
      error: (error, _) => StateMessage.error(
        message: errorText(error),
        onRetry: () => ref.read(habitNotifierProvider.notifier).retryFetch(),
      ),
      data: (habits) {
        if (habits.isEmpty) {
          return Builder(
            builder: (context) => StateMessage(
              figure: Icon(
                Icons.event_busy_rounded,
                size: 44,
                color: AppPalette.of(context).muted,
              ),
              title: 'Belum ada kebiasaan yang dibuat.',
              message: 'Tambahkan kebiasaan di tab Tugas agar riwayat '
                  'check-in muncul di sini.',
            ),
          );
        }
        final isFuture = _selected.isAfter(today);
        final summary = _summaryOf(habits, today, _selected);
        // Yang dijadwalkan hari itu, ditambah yang tetap dikerjakan di luar
        // jadwalnya.
        final entries = habits
            .where((h) =>
                h.isScheduledOn(_selected) || h.getRecordOn(_selected) != null)
            .toList();

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: SectionTitle(
                  _selected == today ? 'Hari ini' : DateId.fullDate(_selected),
                  detail: isFuture
                      ? 'Belum tiba. Check-in dibuka pada harinya.'
                      : summary.isEmpty
                          ? 'Belum ada yang dicatat pada tanggal ini.'
                          : '${summary.done} dari ${summary.scheduled} selesai',
                ),
              ),
              const SizedBox(height: 12),
              if (entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'Tidak ada rutinitas yang dijadwalkan pada hari ini.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                )
              else
                AppPanel(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final habit in entries) ...[
                        if (habit != entries.first)
                          const Divider(indent: 52, endIndent: 16),
                        _DayEntry(
                          habit: habit,
                          date: _selected,
                          isFuture: isFuture,
                          onCheck: () => _check(habit, _selected),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// Check-in dari kalender; kegagalan ditampilkan, tidak diam (P8).
  /// Rutinitas bertarget angka bertambah satu, sama seperti di Dashboard.
  Future<void> _check(HabitModel habit, DateTime day) async {
    final notifier = ref.read(habitNotifierProvider.notifier);
    try {
      if (habit.targetValue <= 1) {
        await notifier.toggleCheckIn(habit.id, day);
      } else if (habit.isCompletedOn(day)) {
        await notifier.decrementHabitProgress(habit.id, day);
      } else {
        await notifier.incrementHabitProgress(habit.id, day);
      }
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, errorText(e), isError: true);
    }
  }
}

/// Arti warna dan batang pada kalender.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final style = Theme.of(context).textTheme.bodySmall;
    Widget item(Widget mark, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: mark),
            const SizedBox(width: 7),
            Flexible(child: Text(label, style: style)),
          ],
        );
    return Wrap(
      spacing: 18,
      runSpacing: 4,
      children: [
        item(
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: p.lime,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Icon(Icons.check_rounded, size: 12, color: p.onLime),
          ),
          'Semua selesai',
        ),
        item(
          const SizedBox(width: 22, child: ShareBar(fraction: 0.5, height: 4)),
          'Sebagian selesai',
        ),
      ],
    );
  }
}

/// Satu rutinitas pada hari yang dipilih. Ketuk barisnya untuk menulis
/// refleksi, ketuk tombol balok untuk check-in.
class _DayEntry extends StatelessWidget {
  const _DayEntry({
    required this.habit,
    required this.date,
    required this.isFuture,
    required this.onCheck,
  });

  final HabitModel habit;
  final DateTime date;
  final bool isFuture;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final record = habit.getRecordOn(date);
    final done = habit.isCompletedOn(date);
    final progressive = habit.targetValue > 1;
    final mood = Mood.fromValue(record?.mood);
    final note = record?.note?.trim() ?? '';
    final photo = record?.momentImagePath ?? '';
    final unit = habit.unit == null ? '' : ' ${habit.unit}';

    final status = [
      if (!done && record?.status == 'skipped') 'Dilewati',
      if (!done && record?.status == 'rest') 'Diliburkan',
      if (progressive)
        '${record?.currentValue ?? 0} / ${habit.targetValue}$unit'
      else if (isFuture && (habit.reminderTime?.isNotEmpty ?? false))
        'Pengingat ${habit.reminderTime}',
    ].join(', ');

    return InkWell(
      key: Key('calendar_entry_${habit.id}'),
      onTap: isFuture
          ? null
          : () => ReflectionBottomSheet.show(context, habit, date),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 10, 6),
        child: Row(
          children: [
            Icon(habitIconFor(habit.title, habit.category), size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      habit.title,
                      style: text.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (status.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(status, style: text.bodySmall),
                    ],
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        note,
                        style: text.bodyMedium,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (mood != null) ...[
              const SizedBox(width: 8),
              Icon(
                mood.icon,
                size: 22,
                semanticLabel: 'Suasana hati: ${mood.label}',
              ),
            ],
            if (photo.isNotEmpty) ...[
              const SizedBox(width: 6),
              Tooltip(
                message: 'Lihat Momen',
                child: InkWell(
                  onTap: () => _showPhoto(context, photo),
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Image.file(
                        File(photo),
                        width: 40,
                        height: 40,
                        cacheWidth: 120,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => Container(
                          width: 40,
                          height: 40,
                          color: p.sunken,
                          child: const Icon(
                            Icons.broken_image_outlined,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(width: 4),
            if (!isFuture)
              BlockCheckButton(
                tapKey: Key('calendar_check_${habit.id}'),
                done: done,
                icon: progressive ? Icons.add : Icons.check,
                label: done
                    ? progressive
                        ? 'Kurangi progres "${habit.title}"'
                        : 'Batalkan selesai "${habit.title}"'
                    : progressive
                        ? 'Tambah progres "${habit.title}"'
                        : 'Tandai "${habit.title}" selesai',
                onPressed: onCheck,
              ),
          ],
        ),
      ),
    );
  }

  void _showPhoto(BuildContext context, String path) {
    final p = AppPalette.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final text = Theme.of(dialogContext).textTheme;
        return Dialog(
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 8, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            habit.title,
                            style: text.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(DateId.fullDate(date), style: text.bodySmall),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup foto',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(dialogContext),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.65,
                ),
                child: Image.file(
                  File(path),
                  fit: BoxFit.contain,
                  semanticLabel: 'Foto momen ${habit.title}',
                  errorBuilder: (_, _, _) => Container(
                    height: 180,
                    width: double.infinity,
                    color: p.sunken,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.broken_image_outlined, size: 36),
                        const SizedBox(height: 8),
                        Text(
                          'Foto tidak ditemukan di HP ini. Mungkin sudah '
                          'dihapus atau diambil dari HP lain.',
                          textAlign: TextAlign.center,
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
