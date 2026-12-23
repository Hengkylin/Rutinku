import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'blocks/block_figure.dart';
import 'blocks/block_geometry.dart' show reduceMotion;

/// Header layar autentikasi: balok berikon yang berputar sekali ke tempatnya,
/// judul, dan deskripsi.
class AuthHeader extends StatelessWidget {
  const AuthHeader({
    super.key,
    this.icon,
    this.figure,
    required this.title,
    required this.subtitle,
  }) : assert(icon != null || figure != null);

  final IconData? icon;

  /// Pengganti balok berikon, mis. logo di halaman Login.
  final Widget? figure;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        figure ?? BlockFigure.icon(icon!, size: 92),
        const SizedBox(height: 18),
        Semantics(
          header: true,
          child: Text(title, style: text.headlineLarge),
        ),
        const SizedBox(height: 8),
        Text(subtitle, style: text.bodyMedium),
      ],
    );
  }
}

/// Memutar [child] sekali dari samping ke depan (perspektif 3D) saat pertama
/// tampil. Langsung diam bila gerakan dikurangi di pengaturan sistem.
class SwingIn extends StatelessWidget {
  const SwingIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 750),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0016)
          ..rotateY((1 - value) * -math.pi * 0.42),
        child: child,
      ),
      child: child,
    );
  }
}

/// Kerangka layar autentikasi: satu kolom selebar maksimal 440 dp yang bisa
/// digulir saat keyboard terbuka. Form berdiri langsung di latar halaman,
/// tanpa kartu tambahan.
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.children,
    this.showBack = true,
    this.leading,
  });

  final List<Widget> children;
  final bool showBack;

  /// Pengganti tombol kembali bawaan.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: showBack ? AppBar(toolbarHeight: 52, leading: leading) : null,
      body: SafeArea(
        // Sedikit di atas tengah: isi terasa seimbang dan tetap di atas
        // keyboard saat kolom pertama diketuk.
        child: Align(
          alignment: const Alignment(0, -0.45),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
