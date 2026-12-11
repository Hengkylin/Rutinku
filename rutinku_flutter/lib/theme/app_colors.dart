import 'package:flutter/painting.dart';

/// Palet warna RutinKu — satu-satunya tempat kode warna yang dipakai
/// berulang (P9: sebelumnya `Color(0xFF1E293B)` dkk. ditulis ulang di
/// puluhan tempat dan konstanta `_navy`/`_lime` dideklarasi ulang per file).
///
/// Skala `slate*` mengikuti palet Tailwind yang dipakai desain aplikasi.
abstract final class AppColors {
  /// Warna utama: header, tombol utama, teks judul.
  static const navy = Color(0xFF1E293B);

  /// Aksen: progres, check-in selesai, FAB.
  static const lime = Color(0xFFD9F99D);

  /// Latar halaman.
  static const background = Color(0xFFF8FAFC);

  static const slate100 = Color(0xFFF1F5F9);
  static const slate200 = Color(0xFFE2E8F0);
  static const slate400 = Color(0xFF94A3B8);
  static const slate500 = Color(0xFF64748B);
  static const slate600 = Color(0xFF475569);
  static const slate700 = Color(0xFF334155);
}
