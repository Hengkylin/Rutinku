import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../utils/validators.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_input_decoration.dart';
import '../widgets/primary_button.dart';
import 'log_viewer_screen.dart';
import 'main_screen.dart';

/// Halaman Login berbasis Supabase Auth.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.authService});

  final AuthService? authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  late final AuthService _auth = widget.authService ?? AuthService();

  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showMessage(String message, {bool isError = true}) =>
      showAppSnackBar(context, message, isError: isError);

  void _goToDashboard() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainScreen()),
      (route) => false,
    );
  }

  Future<void> _handleLogin() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);
    try {
      final response = await _auth.login(
        Validators.normalize(_emailController.text),
        _passwordController.text,
      );

      if (!mounted) return;
      if (response.session != null) {
        _goToDashboard();
      } else {
        _showMessage('Gagal memulai sesi login. Silakan coba lagi.');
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
        AuthHeader(
          // Tekan lama logo untuk membuka Log Aplikasi: jalan pintas
          // diagnosis masalah login sebelum pengguna bisa masuk.
          figure: GestureDetector(
            key: const Key('login_logo'),
            onLongPress: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const LogViewerScreen()),
            ),
            // Logo RutinKu (sama dengan ikon aplikasi di HP).
            child: const SwingIn(
              child: ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(22)),
                child: Image(
                  image: AssetImage('assets/images/rutinku_icon.png'),
                  width: 96,
                  height: 96,
                  semanticLabel: 'Logo RutinKu',
                ),
              ),
            ),
          ),
          title: 'Selamat Datang di RutinKu',
          subtitle: 'Masuk untuk membuka rutinitas yang tersimpan di akunmu.',
        ),
        const SizedBox(height: 28),
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  key: const Key('login_email_field'),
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
                  key: const Key('login_password_field'),
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  enabled: !_isLoading,
                  onFieldSubmitted: (_) => _handleLogin(),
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
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const Key('login_forgot_password_link'),
                    onPressed: _isLoading
                        ? null
                        : () => Navigator.of(context)
                            .pushNamed(AppRoutes.forgotPassword),
                    child: const Text('Lupa Password?'),
                  ),
                ),
                const SizedBox(height: 10),
                PrimaryButton(
                  key: const Key('login_submit_button'),
                  text: 'Login',
                  isLoading: _isLoading,
                  onPressed: _handleLogin,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextButton(
          key: const Key('login_register_link'),
          onPressed: _isLoading
              ? null
              : () => Navigator.of(context).pushNamed(AppRoutes.register),
          child: const Text('Belum punya akun? Daftar'),
        ),
      ],
    );
  }
}
