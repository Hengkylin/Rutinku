import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../utils/validators.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_input_decoration.dart';
import '../widgets/primary_button.dart';
import 'verify_reset_code_screen.dart';

/// Halaman Lupa Password: mengirim kode reset 6 digit ke email via Supabase
/// Auth, lalu membuka layar Masukkan Kode.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.authService});

  final AuthService? authService;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  late final AuthService _auth = widget.authService ?? AuthService();

  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _showMessage(String message, {bool isError = true}) =>
      showAppSnackBar(context, message, isError: isError);

  void _handleBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
    }
  }

  Future<void> _handleSendResetCode() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);
    try {
      final email = Validators.normalize(_emailController.text);
      await _auth.resetPassword(email);

      if (!mounted) return;
      _showMessage('Kode reset telah dikirim ke email Anda', isError: false);
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VerifyResetCodeScreen(email: email, authService: _auth),
        ),
      );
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
      leading: IconButton(
        key: const Key('forgot_password_back_button'),
        icon: const Icon(Icons.arrow_back_rounded),
        tooltip: 'Kembali',
        onPressed: _isLoading ? null : _handleBack,
      ),
      children: [
        const AuthHeader(
          icon: Icons.lock_reset_rounded,
          title: 'Atur Ulang Password',
          subtitle: 'Masukkan email akun RutinKu Anda. Kami akan mengirim '
              'kode ${Validators.otpLength} digit ke sana untuk membuat '
              'password baru.',
        ),
        const SizedBox(height: 28),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('forgot_password_email_field'),
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.done,
                enabled: !_isLoading,
                onFieldSubmitted: (_) => _handleSendResetCode(),
                decoration: authInputDecoration('Email', Icons.email_outlined),
                validator: Validators.validateEmail,
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                key: const Key('forgot_password_submit_button'),
                text: 'Kirim Kode Reset',
                isLoading: _isLoading,
                onPressed: _handleSendResetCode,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
