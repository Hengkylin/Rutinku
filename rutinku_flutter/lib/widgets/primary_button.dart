import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Tombol aksi utama RutinKu (navy, sudut 14, teks tebal) dengan status
/// loading. Dipakai bersama oleh kelima layar autentikasi agar tampilannya
/// seragam dan tidak ditulis ulang di setiap layar.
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
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 0,
      ),
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : Text(
              text,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
    );
  }
}
