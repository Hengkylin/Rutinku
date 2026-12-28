import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../utils/validators.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_input_decoration.dart';
import '../widgets/primary_button.dart';

/// Langkah 3 reset password: membuat password baru. Dibuka oleh
/// `VerifyResetCodeScreen` setelah kode 6 digit dari email terverifikasi
/// (pengguna sudah memiliki sesi recovery).
class UpdatePasswordScreen extends StatefulWidget {
  const UpdatePasswordScreen({super.key, this.authService});

  final AuthService? authService;

  @override
  State<UpdatePasswordScreen> createState() => _UpdatePasswordScreenState();
}

class _UpdatePasswordScreenState extends State<UpdatePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  late final AuthService _auth = widget.authService ?? AuthService();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);
    try {
      await _auth.updatePassword(_passwordController.text);
      if (!mounted) return;

      showAppSnackBar(context, 'Password berhasil diperbarui');
      // Sesi recovery sudah login, jadi langsung ke Beranda.
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.dashboard,
        (route) => false,
      );
    } on AuthException catch (e) {
      if (mounted) showAppSnackBar(context, AuthService.errorMessage(e), isError: true);
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, AuthService.errorMessage(e), isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      children: [
        const AuthHeader(
          icon: Icons.password_rounded,
          title: 'Buat Password Baru',
          subtitle: 'Masukkan password baru untuk akun RutinKu Anda. '
              'Gunakan minimal ${Validators.minPasswordLength} karakter.',
        ),
        const SizedBox(height: 28),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildPasswordField(
                fieldKey: const Key('update_password_field'),
                controller: _passwordController,
                label: 'Password Baru',
                obscure: _obscurePassword,
                onToggle: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                validator: Validators.validatePassword,
                action: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              _buildPasswordField(
                fieldKey: const Key('update_password_confirm_field'),
                controller: _confirmController,
                label: 'Konfirmasi Password Baru',
                obscure: _obscureConfirm,
                onToggle: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
                validator: (value) => Validators.validatePasswordConfirmation(
                  value,
                  _passwordController.text,
                ),
                action: TextInputAction.done,
                onSubmitted: (_) => _handleSubmit(),
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                key: const Key('update_password_submit_button'),
                text: 'Simpan Password',
                isLoading: _isLoading,
                onPressed: _handleSubmit,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordField({
    required Key fieldKey,
    required TextEditingController controller,
    required String label,
    required bool obscure,
    required VoidCallback onToggle,
    required FormFieldValidator<String> validator,
    required TextInputAction action,
    ValueChanged<String>? onSubmitted,
  }) {
    return TextFormField(
      key: fieldKey,
      controller: controller,
      obscureText: obscure,
      autofillHints: const [AutofillHints.newPassword],
      textInputAction: action,
      enabled: !_isLoading,
      onFieldSubmitted: onSubmitted,
      decoration: authInputDecoration(
        label,
        Icons.lock_outline_rounded,
        suffix: PasswordVisibilityButton(
          obscured: obscure,
          onPressed: onToggle,
        ),
      ),
      validator: validator,
    );
  }
}
