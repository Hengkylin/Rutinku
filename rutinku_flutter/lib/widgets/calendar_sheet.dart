import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';

/// Lembar kalender dari logo RutinKu: kepala ungu dengan dua cincin, isinya di
/// bawah. Hanya untuk satu hal terpenting di layar (ringkasan hari ini), supaya
/// bentuknya tetap menjadi penanda, bukan bingkai biasa.
class CalendarSheet extends StatelessWidget {
  const CalendarSheet({
    super.key,
    required this.title,
    required this.child,
    this.titleKey,
  });

  /// Teks di kepala lembar, mis. tanggal hari ini.
  final String title;
  final Key? titleKey;
  final Widget child;

  /// Bagian cincin yang menonjol di atas lembar.
  static const double _ringRise = 12;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: _ringRise),
          child: Material(
            color: p.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sheet),
              side: BorderSide(color: p.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ColoredBox(
                  color: p.brand,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(68, 13, 68, 11),
                    // Satu baris di antara kedua cincin: mengecil di layar
                    // sempit atau dengan huruf sistem besar.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        title,
                        key: titleKey,
                        maxLines: 1,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(color: p.onBrand),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                  child: child,
                ),
              ],
            ),
          ),
        ),
        const Positioned(left: 40, top: 0, child: _Ring()),
        const Positioned(right: 40, top: 0, child: _Ring()),
      ],
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    Widget pill(double width, double height, Color color) => DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(width / 2),
          ),
          child: SizedBox(width: width, height: height),
        );
    return SizedBox(
      width: 22,
      height: 32,
      child: Stack(
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: pill(22, 11, p.brandHole),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: pill(14, 27, p.brandRing),
          ),
        ],
      ),
    );
  }
}
