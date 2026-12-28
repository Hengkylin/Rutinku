import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import 'block_geometry.dart';

/// Gambar balok kecil untuk layar kosong, judul halaman masuk, dan dialog
/// target tercapai. Berputar sekali ke posisinya saat muncul, lalu diam.
///
/// Dengan [icon]: satu balok lebar dengan ikon tercetak di atasnya.
/// Dengan [heights]: deret balok (0 = ubin rata, 1 = penuh), mis. tangga
/// yang menanjak untuk "belum ada data, mulai dari satu".
class BlockFigure extends StatefulWidget {
  const BlockFigure.icon(IconData this.icon, {super.key, this.size = 88})
      : heights = const [];

  const BlockFigure.steps(this.heights, {super.key, this.size = 120})
      : icon = null;

  final IconData? icon;
  final List<double> heights;

  /// Lebar gambar (dp).
  final double size;

  @override
  State<BlockFigure> createState() => _BlockFigureState();
}

class _BlockFigureState extends State<BlockFigure>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_turn.isAnimating || _turn.isCompleted) return;
    if (reduceMotion(context)) {
      _turn.value = 1;
    } else {
      _turn.forward();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isIcon = widget.icon != null;
    // Dialog memaksa ikonnya selebar dialog. Align menjaga gambar tetap
    // sebesar [size], kalau tidak balok membesar dan menimpa judul.
    return Align(
      widthFactor: 1,
      heightFactor: 1,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(widget.size, widget.size * (isIcon ? 0.86 : 0.72)),
            painter: _FigurePainter(
              icon: widget.icon,
              heights: widget.heights,
              palette: AppPalette.of(context),
              turn: _turn,
            ),
          ),
        ),
      ),
    );
  }
}

class _FigurePainter extends CustomPainter {
  _FigurePainter({
    required this.icon,
    required this.heights,
    required this.palette,
    required this.turn,
  }) : super(repaint: turn);

  final IconData? icon;
  final List<double> heights;
  final AppPalette palette;
  final Animation<double> turn;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutCubic.transform(turn.value);
    if (icon != null) {
      _paintIconBlock(canvas, size, t);
    } else {
      _paintSteps(canvas, size, t);
    }
  }

  void _paintIconBlock(Canvas canvas, Size size, double t) {
    final camera = BlockCamera(
      yaw: -0.42 - (1 - t) * 1.2,
      pitch: 0.86,
      distance: 9,
      scale: size.width / 2.75,
      center: Offset(size.width / 2, size.height * 0.62),
    );
    final box = BlockBox(
      x: 0,
      y: 0,
      width: 1.75,
      depth: 1.75,
      height: 0.62 * t,
      color: palette.primary,
      radius: 0.3,
    );
    _shadow(canvas, camera, [box]);
    paintBlock(canvas, camera, box);

    const unit = 100.0;
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon!.codePoint),
        style: TextStyle(
          fontFamily: icon!.fontFamily,
          package: icon!.fontPackage,
          fontSize: 1.15 * unit,
          color: palette.onPrimary,
        ),
      ),
    )..layout();
    canvas
      ..save()
      ..transform(camera.planeMatrix(box.top).storage)
      ..scale(1 / unit);
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
    painter.dispose();
  }

  void _paintSteps(Canvas canvas, Size size, double t) {
    final count = heights.length;
    final camera = BlockCamera(
      yaw: -0.5 - (1 - t) * 0.9,
      pitch: 0.6,
      distance: 12,
      scale: size.width / (count + 1.5),
      center: Offset(size.width / 2, size.height * 0.66),
    );
    final boxes = [
      for (var i = 0; i < count; i++)
        BlockBox(
          x: i - (count - 1) / 2,
          y: 0,
          width: 0.82,
          depth: 0.82,
          height: math.max(0.08, 1.5 * heights[i] * t),
          color: heights[i] == 0
              ? palette.blockEmpty
              : heights[i] >= 1
                  ? palette.lime
                  : palette.blockPartial,
          edge: heights[i] >= 1 ? palette.blockEdge : null,
        ),
    ];
    _shadow(canvas, camera, boxes);
    final order = [...boxes]..sort(
        (a, b) =>
            camera.depthOf(b.x, b.y).compareTo(camera.depthOf(a.x, a.y)),
      );
    for (final box in order) {
      paintBlock(canvas, camera, box);
    }
  }

  void _shadow(Canvas canvas, BlockCamera camera, List<BlockBox> boxes) {
    canvas.drawPath(
      blockShadowPath(camera, boxes),
      Paint()
        ..color = palette.shadow.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      old.icon != icon || old.heights != heights || old.palette != palette;
}
