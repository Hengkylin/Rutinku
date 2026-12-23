import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/analytics_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../utils/date_id.dart';
import 'blocks/block_geometry.dart' show reduceMotion;

/// Kalender bulanan yang menunjukkan bagian rutinitas selesai pada tiap hari.
///
/// Setiap hari adalah tombol sungguhan: bisa dicapai lewat keyboard dan
/// dibacakan pembaca layar beserta hasilnya ("Kamis, 26 November 2026, 2 dari
/// 4 selesai"). Pergantian bulan membalik lembarannya seperti kalender
/// dinding, dan langsung berganti bila gerakan dikurangi di sistem.
class MonthGrid extends StatefulWidget {
  const MonthGrid({
    super.key,
    required this.focused,
    required this.selected,
    required this.today,
    required this.summaryOf,
    required this.onSelected,
    required this.onFocused,
    this.weekOnly = false,
  });

  /// Bulan (atau minggu, jika [weekOnly]) yang ditampilkan berisi tanggal ini.
  final DateTime focused;
  final DateTime selected;
  final DateTime today;
  final DaySummary Function(DateTime day) summaryOf;
  final ValueChanged<DateTime> onSelected;
  final ValueChanged<DateTime> onFocused;

  /// Tampilkan satu minggu saja, untuk layar yang pendek.
  final bool weekOnly;

  static const double cellHeight = 48;

  @override
  State<MonthGrid> createState() => _MonthGridState();
}

class _MonthGridState extends State<MonthGrid> {
  /// Arah pembalikan lembar terakhir: maju = lembar lama terangkat.
  bool _forward = true;

  DateTime get _start {
    final f = widget.focused;
    return widget.weekOnly
        ? DateId.shift(f, 1 - f.weekday)
        : DateTime(f.year, f.month);
  }

  @override
  void didUpdateWidget(MonthGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focused != widget.focused) {
      _forward = widget.focused.isAfter(oldWidget.focused);
    }
  }

  void _move(int step) {
    final f = widget.focused;
    widget.onFocused(
      widget.weekOnly
          ? DateId.shift(f, 7 * step)
          : DateTime(f.year, f.month + step),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final unit = widget.weekOnly ? 'Minggu' : 'Bulan';
    final showsToday = widget.selected == widget.today &&
        widget.focused.year == widget.today.year &&
        widget.focused.month == widget.today.month;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  DateId.monthYear(widget.focused),
                  key: const Key('calendar_month_title'),
                  style: text.titleLarge,
                ),
              ),
            ),
            if (!showsToday)
              TextButton(
                key: const Key('calendar_today_button'),
                onPressed: () {
                  widget.onFocused(widget.today);
                  widget.onSelected(widget.today);
                },
                child: const Text('Hari ini'),
              ),
            IconButton(
              key: const Key('calendar_previous'),
              tooltip: '$unit sebelumnya',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _move(-1),
            ),
            IconButton(
              key: const Key('calendar_next'),
              tooltip: '$unit berikutnya',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _move(1),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final day in DateId.daysShort)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(day, style: text.labelSmall),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (velocity.abs() > 120) _move(velocity < 0 ? 1 : -1);
          },
          child: AnimatedSwitcher(
            duration: reduceMotion(context)
                ? Duration.zero
                : const Duration(milliseconds: 420),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [
                // Lembar yang bergerak selalu di atas lembar yang diam.
                if (_forward) ?current,
                ...previous,
                if (!_forward) ?current,
              ],
            ),
            transitionBuilder: (child, animation) {
              final incoming = child.key == ValueKey(_start);
              if (incoming == _forward) return child;
              return AnimatedBuilder(
                animation: animation,
                child: child,
                builder: (context, child) => Transform(
                  alignment: Alignment.topCenter,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0014)
                    ..rotateX((1 - animation.value) * math.pi / 2),
                  child: child,
                ),
              );
            },
            child: ColoredBox(
              key: ValueKey(_start),
              color: p.surface,
              child: _buildPage(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPage() {
    final start = _start;
    final lead = widget.weekOnly ? 0 : start.weekday - 1;
    final count = widget.weekOnly
        ? 7
        : DateTime(start.year, start.month + 1, 0).day;
    // Selalu 6 baris agar isi di bawah kalender tidak meloncat saat bulan
    // berganti.
    final rows = widget.weekOnly ? 1 : 6;
    return Column(
      children: [
        for (var row = 0; row < rows; row++)
          SizedBox(
            height: MonthGrid.cellHeight,
            child: Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: switch (row * 7 + column - lead) {
                      final i when i >= 0 && i < count =>
                        _buildDay(DateId.shift(start, i)),
                      _ => const SizedBox.shrink(),
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildDay(DateTime day) {
    final isFuture = day.isAfter(widget.today);
    return _DayCell(
      day: day,
      summary: isFuture ? null : widget.summaryOf(day),
      isToday: day == widget.today,
      isSelected: day == widget.selected,
      onTap: () => widget.onSelected(day),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.summary,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  final DateTime day;

  /// `null` untuk hari yang belum tiba.
  final DaySummary? summary;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = summary;
    final complete = s?.isComplete ?? false;
    final tracked = s != null && !s.isEmpty;
    final background = complete
        ? p.lime
        : isToday
            ? p.sunken
            : Colors.transparent;
    final foreground = complete
        ? p.onLime
        : tracked || isToday
            ? p.ink
            : p.muted;

    return Semantics(
      button: true,
      selected: isSelected,
      label: [
        DateId.fullDate(day),
        if (isToday) 'hari ini',
        if (s == null)
          'belum tiba'
        else if (s.isEmpty)
          'tidak ada jadwal'
        else
          '${s.done} dari ${s.scheduled} selesai',
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.control),
            side: isSelected
                ? BorderSide(color: p.ink, width: 2)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('calendar_day_${DateId.key(day)}'),
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${day.day}',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: foreground,
                            fontWeight: isToday || complete
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                    ),
                  ),
                ),
                const SizedBox(height: 1),
                // Centang: semua selesai. Batang: sebagian. Keduanya tetap
                // terbaca tanpa membedakan warna.
                SizedBox(
                  width: 22,
                  height: 12,
                  child: complete
                      ? Icon(Icons.check_rounded, size: 12, color: foreground)
                      : tracked
                          ? Center(
                              child: SizedBox(
                                width: 22,
                                child:
                                    ShareBar(fraction: s.fraction, height: 4),
                              ),
                            )
                          : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Batang datar selebar tempatnya, terisi dari kiri sebesar [fraction]
/// (0 sampai 1), jadi beberapa batang bisa dibandingkan panjangnya.
class ShareBar extends StatelessWidget {
  const ShareBar({
    super.key,
    required this.fraction,
    this.height = 8,
    this.color,
  });

  final double fraction;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: ColoredBox(
          color: p.outline,
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: fraction.clamp(0.0, 1.0),
            child: ColoredBox(color: color ?? p.primary),
          ),
        ),
      ),
    );
  }
}
