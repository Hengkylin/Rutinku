import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../utils/validators.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_input_decoration.dart';
import '../widgets/blocks/block_figure.dart';
import '../widgets/primary_button.dart';
import 'main_screen.dart';

/// Halaman Registrasi akun baru berbasis Supabase Auth.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.authService});

  final AuthService? authService;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late final AuthService _auth = widget.authService ?? AuthService();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _showMessage(String message, {bool isError = true}) =>
      showAppSnackBar(context, message, isError: isError);

  /// Dialog wajib (tidak bisa ditutup dengan tap di luar) yang meminta
  /// pengguna memverifikasi email sebelum login.
  Future<void> _showVerifyEmailDialog(String email) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        key: const Key('register_verify_email_dialog'),
        icon: const BlockFigure.icon(
          Icons.mark_email_unread_outlined,
          size: 96,
        ),
        title: const Text('Cek Email Anda'),
        content: Text(
          'Silakan cek email Anda untuk verifikasi. Kami telah mengirim link '
          'verifikasi ke $email. Setelah akun terverifikasi, silakan login.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton(
            key: const Key('register_verify_email_ok'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Ke Halaman Login'),
          ),
        ],
      ),
    );
  }

  void _goToLogin() {
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (route) => false,
    );
  }

  void _goToDashboard() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainScreen()),
      (route) => false,
    );
  }

  Future<void> _handleRegister() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);
    try {
      final email = Validators.normalize(_emailController.text);
      final response = await _auth.register(email, _passwordController.text);

      if (!mounted) return;
      if (response.session == null) {
        // "Confirm email" aktif di Supabase: akun belum bisa dipakai sebelum
        // diverifikasi, jadi jangan masuk ke Beranda.
        setState(() => _isLoading = false); // request selesai; hentikan spinner
        await _showVerifyEmailDialog(email);
        if (mounted) _goToLogin();
      } else {
        // Hanya terjadi jika "Confirm email" dimatikan di Supabase (tidak ada
        // email verifikasi yang dikirim), sehingga sesi langsung aktif.
        _goToDashboard();
      }
    } on AuthException catch (e) {
      if (mounted) _showMessage(AuthService.errorMessage(e));
    } catch (e) {
      if (mounted) _showMessage(AuthService.errorMessage(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      showBack: false,
      children: [
        const AuthHeader(
          icon: Icons.person_add_alt_1_rounded,
          title: 'Buat Akun Baru',
          subtitle: 'Dengan akun, rutinitasmu punya cadangan di cloud dan bisa '
              'dibuka lagi saat ganti HP.',
        ),
        const SizedBox(height: 28),
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  key: const Key('register_email_field'),
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  enabled: !_isLoading,
                  decoration: authInputDecoration(
                    'Email',
                    Icons.email_outlined,
                  ),
                  validator: Validators.validateEmail,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('register_password_field'),
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.next,
                  enabled: !_isLoading,
                  decoration: authInputDecoration(
                    'Password',
                    Icons.lock_outline_rounded,
                    suffix: PasswordVisibilityButton(
                      obscured: _obscurePassword,
                      onPressed: () => setState(
                        () => _obscurePassword = !_obscurePassword,
                      ),
                    ),
                  ),
                  validator: Validators.validatePassword,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('register_confirm_password_field'),
                  controller: _confirmPasswordController,
                  obscureText: _obscureConfirmPassword,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.done,
                  enabled: !_isLoading,
                  onFieldSubmitted: (_) => _handleRegister(),
                  decoration: authInputDecoration(
                    'Konfirmasi Password',
                    Icons.lock_outline_rounded,
                    suffix: PasswordVisibilityButton(
                      obscured: _obscureConfirmPassword,
                      onPressed: () => setState(
                        () => _obscureConfirmPassword =
                            !_obscureConfirmPassword,
                      ),
                    ),
                  ),
                  validator: (value) =>
                      Validators.validatePasswordConfirmation(
                    value,
                    _passwordController.text,
                  ),
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  key: const Key('register_submit_button'),
                  text: 'Register',
                  isLoading: _isLoading,
                  onPressed: _handleRegister,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextButton(
          key: const Key('register_login_link'),
          onPressed: _isLoading ? null : _goToLogin,
          child: const Text('Sudah punya akun? Login'),
        ),
      ],
    );
  }
}
