import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import 'block_geometry.dart';

/// Tombol check-in berbentuk balok: turun saat ditekan, lalu berbalik ke sisi
/// toska ketika rutinitas selesai. Balikan itu adalah umpan balik utama
/// check-in, jadi gerakannya hanya terjadi saat status berubah.
///
/// Satu-satunya tombol bertubuh 3D di aplikasi. Tombol lain datar supaya
/// "tombol balok = menyelesaikan rutinitas" tetap jelas.
class BlockCheckButton extends StatefulWidget {
  const BlockCheckButton({
    super.key,
    required this.done,
    required this.label,
    required this.onPressed,
    this.icon,
    this.doneIcon = Icons.check,
    this.hint,
    this.tapKey,
    this.onLongPress,
  });

  final bool done;

  /// Nama aksi untuk pembaca layar.
  final String label;
  final String? hint;

  /// Key untuk area sentuh. Boleh berubah saat status berubah tanpa
  /// memutus animasi, karena animasinya milik widget ini.
  final Key? tapKey;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;

  /// Ikon sisi "belum". `null` = petak kosong seperti hari yang belum
  /// dicentang di logo, supaya centang hanya berarti selesai.
  final IconData? icon;

  /// Ikon sisi "selesai".
  final IconData doneIcon;

  /// Area sentuh (dp).
  static const double tapSize = 56;

  static const double _face = 42;
  static const double _thickness = 6;

  /// Jarak dari tepi area sentuh ke balok yang terlihat.
  static const EdgeInsets faceInset = EdgeInsets.symmetric(
    horizontal: (tapSize - _face) / 2,
    vertical: (tapSize - _face - _thickness) / 2,
  );

  @override
  State<BlockCheckButton> createState() => _BlockCheckButtonState();
}

class _BlockCheckButtonState extends State<BlockCheckButton>
    with SingleTickerProviderStateMixin {
  static const double _face = BlockCheckButton._face;
  static const double _thickness = BlockCheckButton._thickness;

  late final AnimationController _flip = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.done ? 1 : 0,
  );

  bool _pressed = false;
  bool _focused = false;

  @override
  void didUpdateWidget(BlockCheckButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.done == widget.done) return;
    final target = widget.done ? 1.0 : 0.0;
    if (reduceMotion(context)) {
      _flip.value = target;
    } else {
      _flip.animateTo(target, curve: Curves.easeInOutCubic);
    }
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    return Semantics(
      // Simpul sendiri: tanpa ini label tombol melebur ke teks kartu dan
      // pembaca layar tidak bisa memilih tombolnya.
      container: true,
      button: true,
      checked: widget.done,
      enabled: widget.onPressed != null,
      label: widget.label,
      hint: widget.hint,
      excludeSemantics: true,
      onTap: widget.onPressed,
      onLongPress: widget.onLongPress,
      child: InkResponse(
        key: widget.tapKey,
        onTap: widget.onPressed,
        onLongPress: widget.onLongPress,
        onHighlightChanged: (value) => setState(() => _pressed = value),
        onFocusChange: (value) => setState(() => _focused = value),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        focusColor: Colors.transparent,
        hoverColor: Colors.transparent,
        mouseCursor: SystemMouseCursors.click,
        child: SizedBox.square(
          dimension: BlockCheckButton.tapSize,
          child: Center(
            child: AnimatedBuilder(
              animation: _flip,
              builder: (context, _) => _buildKey(p),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKey(AppPalette p) {
    final t = _flip.value;
    final showDone = t >= 0.5;
    // 0..90 derajat: sisi lama menutup. 90..0: sisi baru membuka.
    final angle = showDone ? (1 - t) * math.pi : -t * math.pi;
    // Tombol yang selesai duduk lebih rendah, seperti saklar yang sudah turun.
    final sink = _pressed ? _thickness - 1 : _thickness * 0.5 * t;

    final faceColor = showDone ? p.done : p.sunken;
    final sideColor =
        showDone ? shadeColor(p.done, 0.34) : shadeColor(p.blockEmpty, 0.14);
    final border = showDone ? p.blockEdge : p.control;
    final radius = BorderRadius.circular(12);

    return SizedBox(
      width: _face,
      height: _face + _thickness,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: _face,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: sideColor,
                borderRadius: radius,
                border: _focused
                    ? Border.all(
                        color: p.ink,
                        width: 3,
                        strokeAlign: BorderSide.strokeAlignOutside,
                      )
                    : null,
              ),
            ),
          ),
          AnimatedPositioned(
            duration: Duration(milliseconds: _pressed ? 60 : 140),
            left: 0,
            right: 0,
            top: sink,
            height: _face,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.004)
                ..rotateX(angle),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: faceColor,
                  borderRadius: radius,
                  border: Border.all(color: border, width: 1.4),
                ),
                child: Icon(
                  showDone ? widget.doneIcon : widget.icon,
                  size: showDone ? 26 : 22,
                  color: showDone ? p.onDone : p.control,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
