import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// Tombol aksi utama RutinKu dengan status loading. Bentuk dan warna dasarnya
/// dari `elevatedButtonTheme` di `AppTheme`.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false,
  });

  final String text;

  /// `null` = tombol nonaktif (mis. saat proses lain berjalan).
  final VoidCallback? onPressed;

  /// `true` = tampilkan indikator putar dan nonaktifkan tombol.
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(minimumSize: const Size(64, 52)),
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: AppPalette.of(context).ink,
                semanticsLabel: 'Sedang diproses',
              ),
            )
          : Text(text),
    );
  }
}
