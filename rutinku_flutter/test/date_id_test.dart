import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/utils/date_id.dart';
import 'package:rutinku_flutter/utils/habit_icon.dart';

void main() {
  group('DateId', () {
    final day = DateTime(2026, 11, 5, 23, 59); // Kamis

    test('format bahasa Indonesia tanpa initializeDateFormatting()', () {
      expect(DateId.fullDate(day), 'Kamis, 5 November 2026');
      expect(DateId.shortDate(day), 'Kam, 5 Nov');
      expect(DateId.monthYear(day), 'November 2026');
      expect(DateId.key(day), '2026-11-05');
    });

    test('shift memakai hari kalender, juga melewati bulan dan tahun', () {
      expect(DateId.shift(DateTime(2026, 12, 31), 1), DateTime(2027));
      expect(DateId.shift(DateTime(2026, 3), -1), DateTime(2026, 2, 28));
      // 400 hari berturut-turut tetap jatuh di tengah malam (aman dari DST).
      for (var i = 0; i < 400; i++) {
        final d = DateId.shift(DateTime(2026), i);
        expect((d.hour, d.minute), (0, 0));
      }
    });

    test('relative: kemarin, hari ini, besok, lalu tanggal', () {
      expect(DateId.relative(DateTime(2026, 11, 5), day), 'hari ini');
      expect(DateId.relative(DateTime(2026, 11, 4), day), 'kemarin');
      expect(DateId.relative(DateTime(2026, 11, 6), day), 'besok');
      expect(DateId.relative(DateTime(2026, 11, 2), day), 'Sen, 2 Nov');
    });
  });

  group('habitIconFor', () {
    test('ikon mengikuti isi judul, bukan ikon yang sama untuk semua', () {
      expect(habitIconFor('Minum Air'), Icons.water_drop_outlined);
      expect(habitIconFor('Minum obat pagi'), Icons.medication_outlined);
      expect(habitIconFor('Baca Buku'), Icons.menu_book_outlined);
      expect(habitIconFor('Lari Pagi'), Icons.directions_run);
    });

    test('kata dicocokkan utuh', () {
      expect(habitIconFor('Main ke Bairut'), Icons.repeat_rounded);
    });

    test('judul tak dikenal memakai kategori, lalu ikon umum', () {
      expect(habitIconFor('Rutin X', 'Olahraga'), Icons.fitness_center);
      expect(habitIconFor('Rutin X'), Icons.repeat_rounded);
    });
  });
}
