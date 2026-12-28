import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/theme/app_palette.dart';
import 'package:rutinku_flutter/theme/app_theme.dart';

/// Kontras WCAG 2.1 dihitung dari palet, bukan dikira-kira dengan mata.
/// AA: teks biasa >= 4.5:1, batas/ikon kontrol dan balok data >= 3:1.
void main() {
  double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  for (final (name, p) in [
    ('terang', AppPalette.light),
    ('gelap', AppPalette.dark),
  ]) {
    group('Tema $name', () {
      final texts = <String, (Color, Color)>{
        'ink di background': (p.ink, p.background),
        'ink di surface': (p.ink, p.surface),
        'ink di sunken': (p.ink, p.sunken),
        'muted di background': (p.muted, p.background),
        'muted di surface': (p.muted, p.surface),
        'muted di sunken': (p.muted, p.sunken),
        'onPrimary di primary': (p.onPrimary, p.primary),
        'onDone di done': (p.onDone, p.done),
        'onBrand di brand': (p.onBrand, p.brand),
        'ink di blockSlab': (p.ink, p.blockSlab),
        'muted di blockSlab': (p.muted, p.blockSlab),
        'success di surface': (p.success, p.surface),
        'success di background': (p.success, p.background),
        'danger di surface': (p.danger, p.surface),
        'danger di background': (p.danger, p.background),
        'danger di dangerSoft': (p.danger, p.dangerSoft),
        'onDangerFill di dangerFill': (p.onDangerFill, p.dangerFill),
        'warning di surface': (p.warning, p.surface),
        'onSnack di snack': (p.onSnack, p.snack),
        'snackAction di snack': (p.snackAction, p.snack),
      };
      for (final MapEntry(key: label, value: (fg, bg)) in texts.entries) {
        test('teks $label >= 4.5:1', () {
          expect(contrast(fg, bg), greaterThanOrEqualTo(4.5));
        });
      }

      final graphics = <String, (Color, Color)>{
        'control di surface': (p.control, p.surface),
        'control di background': (p.control, p.background),
        'control di sunken': (p.control, p.sunken),
        'primary di background': (p.primary, p.background),
        'blockPartial di sunken': (p.blockPartial, p.sunken),
        'blockPartial di blockSlab': (p.blockPartial, p.blockSlab),
        'blockPartial di surface': (p.blockPartial, p.surface),
      };
      for (final MapEntry(key: label, value: (fg, bg)) in graphics.entries) {
        test('kontrol/grafik $label >= 3:1', () {
          expect(contrast(fg, bg), greaterThanOrEqualTo(3));
        });
      }
    });
  }

  test('setiap gaya teks tema membawa warna dan nama font', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final text = theme.textTheme;
      for (final style in [
        text.displayMedium,
        text.headlineMedium,
        text.titleLarge,
        text.titleMedium,
        text.bodyLarge,
        text.bodyMedium,
        text.bodySmall,
        text.labelLarge,
        text.labelSmall,
      ]) {
        expect(style?.color, isNotNull);
        expect(style?.fontFamily, isNotNull);
      }
    }
  });
}
