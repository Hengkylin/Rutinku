import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import 'blocks/block_geometry.dart' show reduceMotion;

// Gerak untuk panduan awal. Semuanya berjalan sekali lalu berhenti, dan
// langsung di keadaan akhir bila "Kurangi animasi" aktif di sistem.

/// Memunculkan [child] sambil naik sedikit, bergiliran menurut [order], supaya
/// isi halaman terbaca dari atas ke bawah.
class AppearIn extends StatelessWidget {
  const AppearIn({
    super.key,
    this.order = 0,
    this.play = true,
    required this.child,
  });

  final int order;

  /// `false` = belum waktunya, [child] belum terlihat.
  final bool play;
  final Widget child;

  static const int _step = 80;
  static const int _length = 340;

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion(context);
    final total = order * _step + _length;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? 1 : 0, end: still || play ? 1 : 0),
      duration: Duration(milliseconds: total),
      curve: Interval(order * _step / total, 1, curve: Curves.easeOutCubic),
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Lembar yang tergantung di cincin kalender lalu jatuh ke tempatnya, seperti
/// kalender dinding yang baru dibuka.
class SheetDrop extends StatelessWidget {
  const SheetDrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: reduceMotion(context) ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 700),
        // Melewati posisi akhir sedikit, seperti kertas yang berayun.
        curve: Curves.easeOutBack,
        builder: (context, value, child) => Transform(
          alignment: Alignment.topCenter,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0014)
            ..rotateX((1 - value) * 1.2),
          child: child,
        ),
        child: child,
      );
}

/// Teks yang berganti dengan bergulir ke atas, seperti angka penghitung.
/// Pembaca layar hanya mendengar teks yang baru.
class SwapText extends StatelessWidget {
  const SwapText(this.text, {super.key, this.style, this.announce = true});

  final String text;
  final TextStyle? style;

  /// Dibacakan otomatis saat berganti.
  final bool announce;

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion(context);
    return Semantics(
      label: text,
      liveRegion: announce,
      excludeSemantics: true,
      child: AnimatedSwitcher(
        duration: Duration(milliseconds: still ? 0 : 320),
        reverseDuration: Duration(milliseconds: still ? 0 : 110),
        // Teks baru menunggu yang lama hilang, supaya tidak bertumpuk.
        switchInCurve: const Interval(0.34, 1, curve: Curves.easeOutCubic),
        layoutBuilder: (current, previous) => Stack(
          children: [...previous, ?current],
        ),
        transitionBuilder: (child, animation) {
          final incoming = child.key == ValueKey(text);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(
                begin: Offset(0, incoming ? 0.5 : -0.5),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: Text(text, key: ValueKey(text), style: style),
      ),
    );
  }
}

/// Garis yang melebar dua kali dari tepi [child]: "ketuk di sini". Berhenti
/// sendiri, dan hilang begitu [play] menjadi `false`.
class TapHint extends StatefulWidget {
  const TapHint({
    super.key,
    required this.play,
    required this.child,
    this.delay = 500,
    this.radius = AppRadius.control,
    this.inset = EdgeInsets.zero,
  });

  final bool play;

  /// Jeda sebelum petunjuk muncul (milidetik), supaya isinya terbaca dulu.
  final int delay;
  final double radius;

  /// Jarak dari tepi [child] ke bentuk yang terlihat.
  final EdgeInsets inset;
  final Widget child;

  @override
  State<TapHint> createState() => _TapHintState();
}

class _TapHintState extends State<TapHint>
    with SingleTickerProviderStateMixin {
  static const int _pulse = 850;
  static const int _pulses = 2;

  int get _total => widget.delay + _pulse * _pulses;

  late final AnimationController _hint = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _total),
  );

  bool _played = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(TapHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _hint.dispose();
    super.dispose();
  }

  void _sync() {
    if (!widget.play) {
      _hint.value = 0;
    } else if (!_played && !reduceMotion(context)) {
      _played = true;
      _hint.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _RipplePainter(
          hint: _hint,
          total: _total,
          delay: widget.delay,
          pulse: _pulse,
          radius: widget.radius,
          inset: widget.inset,
          color: AppPalette.of(context).primary,
        ),
        child: widget.child,
      );
}

class _RipplePainter extends CustomPainter {
  _RipplePainter({
    required this.hint,
    required this.total,
    required this.delay,
    required this.pulse,
    required this.radius,
    required this.inset,
    required this.color,
  }) : super(repaint: hint);

  final Animation<double> hint;
  final int total;
  final int delay;
  final int pulse;
  final double radius;
  final EdgeInsets inset;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final elapsed = hint.value * total - delay;
    if (elapsed <= 0 || hint.value == 1) return;
    final t = (elapsed / pulse) % 1;
    final spread = 12 * Curves.easeOut.transform(t);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        inset.deflateRect(Offset.zero & size).inflate(spread),
        Radius.circular(radius + spread),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color.withValues(alpha: 1 - t),
    );
  }

  // Ketukan diteruskan ke anaknya.
  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_RipplePainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.inset != inset ||
      old.total != total;
}

/// Lonceng yang berayun sekali, makin pelan sampai diam: tanda pengingat baru
/// saja aktif.
class BellSwing extends StatelessWidget {
  const BellSwing({super.key, required this.play, required this.child});

  final bool play;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: play && !reduceMotion(context) ? 0 : 1, end: 1),
        duration: const Duration(milliseconds: 900),
        builder: (context, value, child) => Transform.rotate(
          alignment: Alignment.topCenter,
          angle: math.sin(value * math.pi * 6) * (1 - value) * 0.5,
          child: child,
        ),
        child: child,
      );
}
