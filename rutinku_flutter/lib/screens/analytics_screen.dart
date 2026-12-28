import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/assistant_notifier.dart';
import '../notifiers/habit_notifier.dart';
import '../notifiers/nav_notifier.dart';
import '../notifiers/today_notifier.dart';
import '../services/analytics_service.dart';
import '../theme/app_palette.dart';
import '../utils/date_id.dart';
import '../utils/habit_icon.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/blocks/block_figure.dart';
import '../widgets/month_grid.dart' show ShareBar;
import '../widgets/page_parts.dart';

/// Halaman Analitik: hanya menampilkan hasil dari [AnalyticsService].
/// Seluruh perhitungan ada di service, bukan di widget ini.
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  /// Lebar konten minimum agar dua kartu ringkasan muat berdampingan.
  /// Layar < 360dp dikurangi padding 2 × 20 → kartu ditumpuk (issue #8).
  static const double summaryRowMinWidth = 320;

  /// Teks selisih, mis. "+17,9% dari minggu lalu" atau "-5% dari minggu lalu".
  static String formatProgressDelta(double delta) {
    if (delta.abs() < 0.05) return 'Sama dengan minggu lalu';
    final sign = delta > 0 ? '+' : '-';
    return '$sign${formatPercent(delta.abs())} dari minggu lalu';
  }

  /// 17.857 → "17,9%", 100.0 → "100%".
  static String formatPercent(double value) {
    final fixed = value.toStringAsFixed(1);
    final trimmed = fixed.endsWith('.0')
        ? fixed.substring(0, fixed.length - 2)
        : fixed;
    return '${trimmed.replaceAll('.', ',')}%';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habitState = ref.watch(habitNotifierProvider);
    final today = ref.watch(todayProvider);

    return Scaffold(
      body: SafeArea(
        child: habitState.when(
          loading: () => const Center(
            child: CircularProgressIndicator(semanticsLabel: 'Memuat analitik'),
          ),
          error: (error, _) => StateMessage.error(
            message: errorText(error),
            onRetry: () =>
                ref.read(habitNotifierProvider.notifier).retryFetch(),
          ),
          data: (habits) => habits.isEmpty
              ? const StateMessage(
                  figure: BlockFigure.steps([0.35, 0.7, 1], size: 150),
                  title: 'Belum ada data analitik',
                  message: 'Tambahkan kebiasaan di tab Tugas dan lakukan '
                      'check-in untuk melihat perkembanganmu di sini.',
                )
              : _Content(
                  habits: habits,
                  service: AnalyticsService(habits, now: today),
                  onAskAssistant: () {
                    ref.read(assistantProvider.notifier).ask('Beri saran');
                    ref.read(bottomNavIndexProvider.notifier).state =
                        MainTab.assistant.index;
                  },
                ),
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({
    required this.habits,
    required this.service,
    required this.onAskAssistant,
  });

  final List<HabitModel> habits;
  final AnalyticsService service;
  final VoidCallback onAskAssistant;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            const ScreenTitle(
              'Analitik',
              subtitle: 'Dihitung dari check-in yang tersimpan di HP ini',
              padding: EdgeInsets.only(top: 18, bottom: 16),
            ),
            // Di layar sempit kedua kartu ditumpuk agar judul kebiasaan dan
            // keterangan tidak terpotong (issue #8).
            LayoutBuilder(
              builder: (context, constraints) {
                final consistent = _buildConsistent();
                final missed = _buildMissedDay();
                if (constraints.maxWidth < AnalyticsScreen.summaryRowMinWidth) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      consistent,
                      const SizedBox(height: 12),
                      missed,
                    ],
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: consistent),
                      const SizedBox(width: 12),
                      Expanded(child: missed),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            _WeeklySection(service: service),
            const SizedBox(height: 28),
            _MissedSection(missed: service.missedPerWeekday()),
            const SizedBox(height: 28),
            _HabitSection(habits: habits, service: service),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              key: const Key('analytics_ask_assistant'),
              onPressed: onAskAssistant,
              icon: const Icon(Icons.forum_outlined, size: 20),
              label: const Text('Minta saran ke Asisten'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConsistent() {
    final habit = service.getMostConsistentHabit();
    final tally = habit == null
        ? null
        : service.tally(
            habit,
            startDaysAgo: 0,
            days: AnalyticsService.consistencyWindowDays,
          );
    return _SummaryCard(
      key: const Key('analytics_most_consistent'),
      label: 'Paling konsisten',
      value: habit?.title ?? 'Belum ada',
      caption: tally == null || tally.scheduled == 0
          ? 'Belum ada jadwal yang lewat'
          : '${tally.done} dari ${tally.scheduled} kali dalam '
              '${AnalyticsService.consistencyWindowDays} hari',
    );
  }

  Widget _buildMissedDay() {
    final day = service.getMostMissedDay();
    return _SummaryCard(
      key: const Key('analytics_most_missed_day'),
      label: 'Paling sering terlewat',
      value: day ?? 'Tidak ada',
      caption: day == null
          ? 'Tidak ada yang terlewat dalam 4 minggu'
          : '${service.missedPerWeekday()[DateId.days.indexOf(day)]} kali '
              'dalam 4 minggu',
    );
  }
}

/// Kartu ringkasan: keterangan, jawabannya, lalu buktinya.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
  });

  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.bodySmall),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(caption, style: text.bodySmall),
        ],
      ),
    );
  }
}

class _WeeklySection extends StatelessWidget {
  const _WeeklySection({required this.service});

  final AnalyticsService service;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final rates = service.getWeeklyCompletionRates();
    final delta = service.getWeeklyProgressComparison();
    final comparable = service.hasPreviousWeek;
    final (icon, color) = !comparable || delta.abs() < 0.05
        ? (Icons.trending_flat_rounded, p.muted)
        : delta > 0
            ? (Icons.trending_up_rounded, p.success)
            : (Icons.trending_down_rounded, p.danger);

    return AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(
            'Apakah minggu ini membaik?',
            detail: 'Bagian jadwal yang selesai, 7 hari dibanding 7 hari '
                'sebelumnya',
          ),
          const SizedBox(height: 18),
          Semantics(
            label: 'Minggu lalu '
                '${AnalyticsScreen.formatPercent(rates.lastWeek)}, minggu ini '
                '${AnalyticsScreen.formatPercent(rates.thisWeek)}',
            excludeSemantics: true,
            child: _WeeklyBarChart(
              lastWeek: rates.lastWeek,
              thisWeek: rates.thisWeek,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  comparable
                      ? AnalyticsScreen.formatProgressDelta(delta)
                      : 'Belum ada catatan minggu lalu untuk dibandingkan',
                  key: const Key('analytics_weekly_delta'),
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(color: color),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Grafik 2 batang: "Minggu Lalu" vs "Minggu Ini" (skala 0–100%).
class _WeeklyBarChart extends StatelessWidget {
  const _WeeklyBarChart({required this.lastWeek, required this.thisWeek});

  final double lastWeek;
  final double thisWeek;

  static const _labels = ['Minggu Lalu', 'Minggu Ini'];
  static const double _plotHeight = 156;
  static const double _leftTitlesWidth = 40;

  @override
  Widget build(BuildContext context) {
    // Ruang label bawah ikut membesar saat ukuran teks sistem diperbesar,
    // agar persentase dan label minggu tidak terpotong (issue #8).
    final bottomTitlesHeight = MediaQuery.textScalerOf(context).scale(40) + 8;

    return LayoutBuilder(
      builder: (context, constraints) {
        final groupWidth = (constraints.maxWidth - _leftTitlesWidth) / 2;
        return SizedBox(
          height: _plotHeight + bottomTitlesHeight,
          child: _buildChart(
            context,
            barWidth: (groupWidth * 0.4).clamp(16.0, 44.0).toDouble(),
            labelWidth: groupWidth,
            bottomTitlesHeight: bottomTitlesHeight,
          ),
        );
      },
    );
  }

  Widget _buildChart(
    BuildContext context, {
    required double barWidth,
    required double labelWidth,
    required double bottomTitlesHeight,
  }) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final values = [lastWeek, thisWeek];
    // Minggu ini yang ditanyakan, jadi hanya batang itu yang berwarna penuh.
    final colors = [p.control, p.primary];

    return BarChart(
      key: const Key('analytics_weekly_chart'),
      duration: Duration.zero,
      BarChartData(
        minY: 0,
        maxY: 100,
        alignment: BarChartAlignment.spaceAround,
        barTouchData: const BarTouchData(enabled: false),
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: 50,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: p.outline, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: _leftTitlesWidth,
              interval: 50,
              getTitlesWidget: (value, meta) => Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text('${value.toInt()}%', style: text.labelSmall),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: bottomTitlesHeight,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= values.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  // Label diperkecil (bukan dipotong) jika kolom grafik
                  // lebih sempit dari teksnya.
                  child: SizedBox(
                    width: labelWidth,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AnalyticsScreen.formatPercent(values[index]),
                            style: text.titleMedium,
                          ),
                          Text(_labels[index], style: text.bodySmall),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < values.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: values[i],
                  width: barWidth,
                  color: colors[i],
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Jumlah jadwal terlewat per hari dalam seminggu. Tidak memakai panel, agar
/// iramanya berbeda dari bagian di atasnya.
class _MissedSection extends StatelessWidget {
  const _MissedSection({required this.missed});

  /// Indeks 0 = Senin.
  final List<int> missed;

  static const double _barHeight = 84;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final most = missed.reduce(math.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle(
          'Hari apa yang sering terlewat?',
          detail: 'Jumlah jadwal yang tidak selesai dalam 28 hari. '
              'Libur tidak dihitung.',
        ),
        const SizedBox(height: 14),
        if (most == 0)
          Text(
            'Tidak ada yang terlewat. Semua jadwal yang sudah lewat selesai.',
            style: text.bodyMedium,
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Semantics(
                    label: '${DateId.days[i]} ${missed[i]} kali terlewat',
                    excludeSemantics: true,
                    child: Column(
                      children: [
                        Text(
                          '${missed[i]}',
                          style: missed[i] == most
                              ? text.titleSmall
                              : text.bodySmall,
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 24,
                          height: math.max(2, _barHeight * missed[i] / most),
                          decoration: BoxDecoration(
                            color: missed[i] == most ? p.primary : p.control,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ),
                        Divider(color: p.outline, height: 1),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            DateId.daysShort[i],
                            style: text.labelMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Konsistensi setiap rutinitas, dari yang paling terjaga.
class _HabitSection extends StatelessWidget {
  const _HabitSection({required this.habits, required this.service});

  final List<HabitModel> habits;
  final AnalyticsService service;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final rows = [
      for (final habit in habits)
        (
          habit: habit,
          tally: service.tally(
            habit,
            startDaysAgo: 0,
            days: AnalyticsService.consistencyWindowDays,
          ),
        ),
    ]..sort((a, b) => b.tally.percent.compareTo(a.tally.percent));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle(
          'Konsistensi tiap rutinitas',
          detail: '30 hari terakhir, sesuai jadwalnya',
        ),
        const SizedBox(height: 6),
        for (final (:habit, :tally) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: MergeSemantics(
              child: Row(
                children: [
                  Icon(habitIconFor(habit.title, habit.category), size: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Text(habit.title, style: text.titleSmall),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              tally.scheduled == 0
                                  ? 'Belum ada jadwal'
                                  : '${tally.done} dari ${tally.scheduled}',
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        ShareBar(fraction: tally.percent / 100),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
