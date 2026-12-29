import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../services/analytics_service.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_id.dart';
import 'block_geometry.dart';

/// 28 hari terakhir sebagai papan balok 3D: 4 baris minggu, 7 kolom hari,
/// hari ini di sudut kanan depan. Tinggi balok = bagian rutinitas yang
/// selesai; toska = semuanya selesai.
///
/// Geser mendatar untuk memutar, ketuk balok (atau tombol panah saat fokus)
/// untuk memilih hari. Bentuknya mengambil kalender di logo RutinKu.
class BlockCalendar extends StatefulWidget {
  const BlockCalendar({
    super.key,
    required this.days,
    required this.selected,
    required this.onSelected,
    this.demo = false,
  }) : assert(days.length == dayCount);

  static const int columns = 7;
  static const int rows = 4;
  static const int dayCount = columns * rows;

  /// Sudut awal: sudut "hari ini" paling dekat dengan penonton.
  static const double homeYaw = -0.5;

  /// Urut dari hari terlama; elemen terakhir = hari ini.
  final List<DaySummary> days;
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  /// Peragaan di panduan awal: papannya berputar ke posisi awal setiap kali
  /// dibuka, dan bergelombang saat hari ini penuh. Beranda tidak memakainya
  /// karena dibuka berkali-kali sehari.
  final bool demo;

  /// Kalimat untuk satu hari, mis. "Hari ini: 3 dari 5 selesai".
  static String describe(DaySummary day, DateTime today) {
    final relative = DateId.relative(day.date, today);
    final name = relative[0].toUpperCase() + relative.substring(1);
    if (day.isEmpty) return '$name: tidak ada jadwal';
    if (day.isComplete) return '$name: ${day.scheduled} rutinitas, semua selesai';
    return '$name: ${day.done} dari ${day.scheduled} selesai';
  }

  @override
  State<BlockCalendar> createState() => _BlockCalendarState();
}

class _BlockCalendarState extends State<BlockCalendar>
    with TickerProviderStateMixin {
  /// Animasi masuk hanya sekali sejak aplikasi dibuka. Berpindah tab tidak
  /// memutarnya lagi. Peragaan tidak ikut dihitung, supaya balok pengguna
  /// sendiri tetap tumbuh di Beranda setelah panduan.
  static bool _entrancePlayed = false;

  bool _entered = false;

  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.demo ? 1500 : 950),
  );

  /// Perubahan tinggi dan warna setelah check-in.
  late final AnimationController _change = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );

  /// Lompatan kecil yang merambat dari balok hari ini saat harinya penuh.
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
    value: 1,
  );

  late final AnimationController _yaw = AnimationController.unbounded(
    vsync: this,
    value: BlockCalendar.homeYaw,
  );

  late List<DaySummary> _from = widget.days;
  bool _focused = false;
  Size _size = Size.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entered) return;
    _entered = true;
    final play =
        (widget.demo || !_entrancePlayed) && !reduceMotion(context);
    if (!widget.demo) _entrancePlayed = true;
    if (!play) {
      _entrance.value = 1;
      return;
    }
    _entrance.forward();
    if (!widget.demo) return;
    _yaw
      ..value = BlockCalendar.homeYaw - 0.9
      ..animateTo(
        BlockCalendar.homeYaw,
        duration: _entrance.duration,
        curve: Curves.easeOutCubic,
      );
  }

  @override
  void didUpdateWidget(BlockCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    var changed = false;
    for (var i = 0; i < BlockCalendar.dayCount && !changed; i++) {
      changed = widget.days[i] != oldWidget.days[i];
    }
    if (!changed) return;
    _from = oldWidget.days;
    if (reduceMotion(context)) {
      _change.value = 1;
    } else {
      _change.forward(from: 0);
    }
    final filled =
        widget.days.last.isComplete && !oldWidget.days.last.isComplete;
    if (widget.demo && filled && !reduceMotion(context)) {
      _wave.forward(from: 0);
    } else {
      _wave.value = 1;
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    _change.dispose();
    _wave.dispose();
    _yaw.dispose();
    super.dispose();
  }

  DateTime get _today => widget.days.last.date;

  int get _selectedIndex {
    final index = widget.days.indexWhere((d) => d.date == widget.selected);
    return index == -1 ? BlockCalendar.dayCount - 1 : index;
  }

  void _select(int index) {
    if (index < 0 || index >= BlockCalendar.dayCount) return;
    if (index == _selectedIndex) return;
    HapticFeedback.selectionClick();
    widget.onSelected(widget.days[index].date);
  }

  void _onDragUpdate(DragUpdateDetails details) {
    _yaw.stop();
    _yaw.value += details.delta.dx * 0.0085;
  }

  void _onDragEnd(DragEndDetails details) {
    if (reduceMotion(context)) return;
    final velocity =
        (details.velocity.pixelsPerSecond.dx * 0.0085).clamp(-7.0, 7.0);
    if (velocity.abs() < 0.3) return;
    _yaw.animateWith(
      FrictionSimulation(
        0.035,
        _yaw.value,
        velocity,
        tolerance: const Tolerance(velocity: 0.02, distance: 0.002),
      ),
    );
  }

  void _onTapUp(TapUpDetails details) {
    final scene = _sceneFor(AppPalette.of(context));
    final index = scene.indexAt(_size, details.localPosition);
    if (index != null) _select(index);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => -1,
      LogicalKeyboardKey.arrowRight => 1,
      LogicalKeyboardKey.arrowUp => -BlockCalendar.columns,
      LogicalKeyboardKey.arrowDown => BlockCalendar.columns,
      _ => 0,
    };
    if (step == 0) return KeyEventResult.ignored;
    _select(_selectedIndex + step);
    return KeyEventResult.handled;
  }

  _BlockCalendarPainter _sceneFor(AppPalette palette) => _BlockCalendarPainter(
        from: _from,
        to: widget.days,
        selectedIndex: _selectedIndex,
        focused: _focused,
        palette: palette,
        entrance: _entrance,
        change: _change,
        wave: _wave,
        yaw: _yaw,
      );

  @override
  Widget build(BuildContext context) {
    final index = _selectedIndex;
    String describe(int i) => BlockCalendar.describe(widget.days[i], _today);

    return Focus(
      onKeyEvent: _onKey,
      onFocusChange: (value) => setState(() => _focused = value),
      child: Semantics(
        container: true,
        slider: true,
        label: 'Kalender balok, 28 hari terakhir',
        value: describe(index),
        increasedValue: index < BlockCalendar.dayCount - 1
            ? describe(index + 1)
            : null,
        decreasedValue: index > 0 ? describe(index - 1) : null,
        onIncrease: index < BlockCalendar.dayCount - 1
            ? () => _select(index + 1)
            : null,
        onDecrease: index > 0 ? () => _select(index - 1) : null,
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onHorizontalDragUpdate: _onDragUpdate,
            onHorizontalDragEnd: _onDragEnd,
            onTapUp: _onTapUp,
            child: LayoutBuilder(
              builder: (context, constraints) {
                _size = constraints.biggest;
                return RepaintBoundary(
                  child: CustomPaint(
                    size: _size,
                    painter: _sceneFor(AppPalette.of(context)),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _BlockCalendarPainter extends CustomPainter {
  _BlockCalendarPainter({
    required this.from,
    required this.to,
    required this.selectedIndex,
    required this.focused,
    required this.palette,
    required this.entrance,
    required this.change,
    required this.wave,
    required this.yaw,
  }) : super(repaint: Listenable.merge([entrance, change, wave, yaw]));

  final List<DaySummary> from;
  final List<DaySummary> to;
  final int selectedIndex;
  final bool focused;
  final AppPalette palette;
  final Animation<double> entrance;
  final Animation<double> change;
  final Animation<double> wave;
  final Animation<double> yaw;

  static const double _tile = 0.8;
  static const double _flat = 0.07;
  static const double _tallest = 1.12;
  static const double _pitch = 0.78; // ~45 derajat dari lantai
  static const double _ledge = 0.72; // teras depan untuk nama hari

  // Adegan digeser supaya papan beserta terasnya berputar di titik tengah.
  static const double _shiftY = _ledge / 2 - 0.12;

  static double _heightOf(DaySummary day) => day.done == 0
      ? _flat
      : 0.24 + (_tallest - 0.24) * day.fraction.clamp(0.0, 1.0);

  Color _colorOf(DaySummary day) {
    if (day.isEmpty) {
      return Color.lerp(palette.blockSlab, palette.blockEmpty, 0.45)!;
    }
    if (day.done == 0) return palette.blockEmpty;
    return day.isComplete ? palette.done : palette.blockPartial;
  }

  BlockCamera _camera(Size size) => BlockCamera(
        yaw: yaw.value,
        pitch: _pitch,
        scale: math.min(size.width / 9.5, size.height / 6.9),
        center: Offset(size.width / 2, size.height * 0.555),
      );

  List<BlockBox> _boxes() {
    final changeT = Curves.easeOutCubic.transform(change.value);
    return [
      for (var i = 0; i < to.length; i++) _boxAt(i, changeT),
    ];
  }

  BlockBox _boxAt(int i, double changeT) {
    final column = i % BlockCalendar.columns;
    final row = i ~/ BlockCalendar.columns;
    // Balok terlama naik lebih dulu, hari ini terakhir.
    final delay = i / (to.length - 1) * 0.55;
    final local = ((entrance.value - delay) / 0.45).clamp(0.0, 1.0);
    final rise = Curves.easeOutBack.transform(local);

    final height =
        _heightOf(from[i]) + (_heightOf(to[i]) - _heightOf(from[i])) * changeT;
    final color = Color.lerp(_colorOf(from[i]), _colorOf(to[i]), changeT)!;
    final raised = to[i].done > 0;
    return BlockBox(
      x: column - (BlockCalendar.columns - 1) / 2,
      y: (BlockCalendar.rows - 1) / 2 - row + _shiftY,
      z: _hopAt(column, row),
      width: _tile,
      depth: _tile,
      height: math.max(_flat, height * rise),
      color: Color.lerp(palette.blockEmpty, color, local)!,
      edge: raised && to[i].isComplete
          ? palette.blockEdge.withValues(alpha: local)
          : null,
    );
  }

  /// Seberapa jauh balok terangkat dari papan. Baloknya yang melompat, bukan
  /// tingginya yang berubah, karena tinggi adalah data.
  double _hopAt(int column, int row) {
    const right = BlockCalendar.columns - 1;
    const front = BlockCalendar.rows - 1;
    final away = Offset(right - column.toDouble(), front - row.toDouble());
    if (away == Offset.zero) return 0; // hari ini sedang naik sendiri
    final share = away.distance / Offset(right + 0.0, front + 0.0).distance;
    final local = ((wave.value - 0.15 - 0.5 * share) / 0.35).clamp(0.0, 1.0);
    return 0.45 * math.sin(math.pi * local);
  }

  int? indexAt(Size size, Offset position) {
    final camera = _camera(size);
    final boxes = _boxes();
    final order = _paintOrder(camera, boxes).reversed;
    for (final i in order) {
      if (blockHitPath(camera, boxes[i]).contains(position)) return i;
    }
    // Ketukan di sela balok tetap memilih balok terdekat.
    int? nearest;
    var best = camera.scale * 0.75;
    for (final i in order) {
      final box = boxes[i];
      final d = (camera.project(box.x, box.y, box.top) - position).distance;
      if (d < best) {
        best = d;
        nearest = i;
      }
    }
    return nearest;
  }

  List<int> _paintOrder(BlockCamera camera, List<BlockBox> boxes) => [
        for (var i = 0; i < boxes.length; i++) i,
      ]..sort(
          (a, b) => camera
              .depthOf(boxes[b].x, boxes[b].y)
              .compareTo(camera.depthOf(boxes[a].x, boxes[a].y)),
        );

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final camera = _camera(size);

    const slabDepth = BlockCalendar.rows + 0.36 + _ledge;
    final slab = BlockBox(
      x: 0,
      y: _shiftY - _ledge / 2,
      z: -0.3,
      width: BlockCalendar.columns + 0.36,
      depth: slabDepth,
      height: 0.3,
      color: palette.blockSlab,
      radius: 0.42,
      edge: palette.outline,
    );

    // Bayangan lembut papan di halaman: satu-satunya elevasi di layar ini,
    // menandai bahwa papan adalah benda yang bisa diputar.
    canvas.drawPath(
      blockShadowPath(camera, [slab], z: -0.42),
      Paint()
        ..color = palette.shadow.withValues(alpha: 0.2)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, camera.scale * 0.22),
    );
    paintBlock(canvas, camera, slab);

    final boxes = _boxes();
    canvas
      ..save()
      ..clipPath(blockTopPath(camera, slab))
      ..drawPath(
        blockShadowPath(camera, boxes),
        Paint()..color = palette.shadow.withValues(alpha: 0.16),
      )
      ..restore();

    _paintWeekdays(canvas, camera);

    for (final i in _paintOrder(camera, boxes)) {
      paintBlock(canvas, camera, boxes[i]);
      if (i == selectedIndex) _paintSelection(canvas, camera, boxes[i]);
    }
  }

  void _paintSelection(Canvas canvas, BlockCamera camera, BlockBox box) {
    canvas.drawPath(
      blockTopPath(camera, box),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = focused ? 4 : 2.4
        ..strokeJoin = StrokeJoin.round
        ..color = palette.ink,
    );
  }

  /// Nama hari ditulis di teras depan papan, ikut perspektif.
  void _paintWeekdays(Canvas canvas, BlockCamera camera) {
    const unit = 100.0; // ukuran huruf besar lalu dikecilkan agar tajam
    final matrix = camera.planeMatrix(0);
    for (var column = 0; column < BlockCalendar.columns; column++) {
      final day = to[to.length - BlockCalendar.columns + column].date;
      final isToday = column == BlockCalendar.columns - 1;
      final painter = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: DateId.dayShort(day),
          style: TextStyle(
            fontFamily: AppTheme.displayFont,
            fontWeight: FontWeight.w700,
            fontSize: 0.44 * unit,
            color: isToday ? palette.ink : palette.muted,
          ),
        ),
      )..layout();
      canvas
        ..save()
        ..transform(matrix.storage)
        ..translate(
          column - (BlockCalendar.columns - 1) / 2,
          BlockCalendar.rows / 2 - _shiftY + _ledge / 2 - 0.05,
        )
        ..scale(1 / unit);
      painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
      canvas.restore();
      painter.dispose();
    }
  }

  @override
  bool shouldRepaint(_BlockCalendarPainter old) =>
      old.to != to ||
      old.from != from ||
      old.selectedIndex != selectedIndex ||
      old.focused != focused ||
      old.palette != palette;
}
