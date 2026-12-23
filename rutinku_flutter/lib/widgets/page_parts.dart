import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';

/// Wadah tunggal untuk mengelompokkan isi: datar, satu garis tepi, tanpa
/// bayangan. Jangan menaruh [AppPanel] di dalam [AppPanel]; pakai jarak atau
/// `Divider` untuk memisahkan isi di dalamnya.
class AppPanel extends StatelessWidget {
  const AppPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: color ?? p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: p.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Judul besar di puncak tab (Kalender, Analitik, Asisten, Milikku),
/// pengganti AppBar berwarna.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(
    this.title, {
    super.key,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 18, 12, 14),
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: text.headlineLarge),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!, style: text.bodySmall),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Judul bagian di dalam halaman.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.detail});

  final String title;

  /// Keterangan kecil di bawah judul, mis. rentang waktu datanya.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(title, style: text.titleLarge)),
        if (detail != null) ...[
          const SizedBox(height: 3),
          Text(detail!, style: text.bodySmall),
        ],
      ],
    );
  }
}

/// Pesan layar penuh untuk keadaan kosong atau gagal: gambar kecil, sebabnya,
/// dan satu tindakan berikutnya.
class StateMessage extends StatelessWidget {
  const StateMessage({
    super.key,
    required this.figure,
    required this.title,
    this.message,
    this.action,
  });

  /// Keadaan gagal dengan tombol "Coba Lagi".
  factory StateMessage.error({
    Key? key,
    required String message,
    required VoidCallback onRetry,
    Key? retryKey,
    IconData icon = Icons.error_outline_rounded,
  }) =>
      StateMessage(
        key: key,
        figure: Builder(
          builder: (context) =>
              Icon(icon, size: 44, color: AppPalette.of(context).danger),
        ),
        title: message,
        action: ElevatedButton.icon(
          key: retryKey,
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 20),
          label: const Text('Coba Lagi'),
        ),
      );

  final Widget figure;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              figure,
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: text.titleMedium,
              ),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: text.bodySmall,
                ),
              ],
              if (action != null) ...[const SizedBox(height: 18), action!],
            ],
          ),
        ),
      ),
    );
  }
}
