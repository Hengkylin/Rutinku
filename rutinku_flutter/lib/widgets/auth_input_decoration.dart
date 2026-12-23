import 'package:flutter/material.dart';

/// Isi input layar autentikasi (Login, Register, Lupa Password, Password
/// Baru). Warna, garis, dan status error datang dari `AppTheme`.
InputDecoration authInputDecoration(
  String label,
  IconData icon, {
  Widget? suffix,
}) =>
    InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 22),
      suffixIcon: suffix,
    );

/// Tombol mata untuk menampilkan atau menyembunyikan password.
class PasswordVisibilityButton extends StatelessWidget {
  const PasswordVisibilityButton({
    super.key,
    required this.obscured,
    required this.onPressed,
  });

  final bool obscured;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: obscured ? 'Tampilkan password' : 'Sembunyikan password',
        icon: Icon(
          obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          size: 22,
        ),
        onPressed: onPressed,
      );
}
