import 'package:flutter/material.dart';

import '../../models/habit_model.dart';
import '../../theme/app_palette.dart';
import '../../utils/date_id.dart';
import 'block_geometry.dart';

/// Tujuh hari terakhir satu rutinitas sebagai balok kecil: tinggi dan lime
/// berarti selesai, setengah tinggi berarti progres sebagian, rata berarti
/// belum. Hari yang tidak dijadwalkan hanya bertitik. Hari ini paling kanan
/// dan bergaris tepi.
class WeekBlocks extends StatelessWidget {
  const WeekBlocks({super.key, required this.habit, required this.today});

  final HabitModel habit;
  final DateTime today;

  static const double width = 122;
  static const double height = 28;

  @override
  Widget build(BuildContext context) {
    final cells = <_Cell>[];
    var done = 0;
    var scheduled = 0;
    for (var i = 6; i >= 0; i--) {
      final day = DateId.shift(today, -i);
      final record = habit.getRecordOn(day);
      if (habit.isCompletedOn(day)) {
        cells.add(const _Cell(1, _CellKind.done));
        if (habit.isScheduledOn(day)) {
          done++;
          scheduled++;
        }
      } else if (!habit.isScheduledOn(day) || record?.status == 'rest') {
        cells.add(const _Cell(0, _CellKind.off));
        if (habit.isScheduledOn(day)) scheduled++;
      } else {
        scheduled++;
        final value = record?.currentValue ?? 0;
        final share = habit.targetValue > 1 ? value / habit.targetValue : 0.0;
        cells.add(_Cell(
          share.clamp(0.0, 1.0),
          share > 0 ? _CellKind.partial : _CellKind.none,
        ));
      }
    }

    return Semantics(
      label: '7 hari terakhir: $done dari $scheduled hari terjadwal selesai',
      child: CustomPaint(
        size: const Size(width, height),
        painter: _WeekPainter(cells, AppPalette.of(context)),
      ),
    );
  }
}

enum _CellKind { done, partial, none, off }

class _Cell {
  const _Cell(this.share, this.kind);

  final double share;
  final _CellKind kind;

  @override
  bool operator ==(Object other) =>
      other is _Cell && other.share == share && other.kind == kind;

  @override
  int get hashCode => Object.hash(share, kind);
}

class _WeekPainter extends CustomPainter {
  _WeekPainter(this.cells, this.palette);

  final List<_Cell> cells;
  final AppPalette palette;

  /// Proyeksi miring: sisi atas dan kanan digeser ke kanan atas.
  static const Offset _depth = Offset(4.5, -4);

  @override
  void paint(Canvas canvas, Size size) {
    const block = 11.0;
    final step = (size.width - block - _depth.dx) / (cells.length - 1);
    final floor = size.height - 1;
    final tallest = floor + _depth.dy - 1;

    for (var i = 0; i < cells.length; i++) {
      final cell = cells[i];
      final left = i * step;
      if (cell.kind == _CellKind.off) {
        canvas.drawCircle(
          Offset(left + block / 2 + _depth.dx / 2, floor + _depth.dy / 2),
          2,
          Paint()..color = palette.control,
        );
        continue;
      }
      final color = switch (cell.kind) {
        _CellKind.done => palette.lime,
        _CellKind.partial => palette.blockPartial,
        _ => palette.blockEmpty,
      };
      final h = switch (cell.kind) {
        _CellKind.done => tallest,
        _CellKind.partial => 6 + (tallest - 6) * cell.share,
        _ => 3.0,
      };
      _paintOblique(
        canvas,
        Rect.fromLTRB(left, floor - h, left + block, floor),
        color,
        outline: i == cells.length - 1
            ? palette.ink
            : (cell.kind == _CellKind.done ? palette.blockEdge : null),
        outlineWidth: i == cells.length - 1 ? 1.4 : 0.8,
      );
    }
  }

  void _paintOblique(
    Canvas canvas,
    Rect front,
    Color color, {
    Color? outline,
    double outlineWidth = 1,
  }) {
    final paint = Paint();
    final top = Path()
      ..addPolygon([
        front.topLeft,
        front.topLeft + _depth,
        front.topRight + _depth,
        front.topRight,
      ], true);
    final side = Path()
      ..addPolygon([
        front.topRight,
        front.topRight + _depth,
        front.bottomRight + _depth,
        front.bottomRight,
      ], true);
    canvas
      ..drawRect(front, paint..color = shadeColor(color, 0.13))
      ..drawPath(side, paint..color = shadeColor(color, 0.38))
      ..drawPath(top, paint..color = color);
    if (outline == null) return;
    final silhouette = Path()
      ..addPolygon([
        front.bottomLeft,
        front.topLeft,
        front.topLeft + _depth,
        front.topRight + _depth,
        front.bottomRight + _depth,
        front.bottomRight,
      ], true);
    canvas.drawPath(
      silhouette,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = outlineWidth
        ..strokeJoin = StrokeJoin.round
        ..color = outline,
    );
  }

  @override
  bool shouldRepaint(_WeekPainter old) {
    if (old.palette != palette) return true;
    for (var i = 0; i < cells.length; i++) {
      if (old.cells[i] != cells[i]) return true;
    }
    return false;
  }
}
