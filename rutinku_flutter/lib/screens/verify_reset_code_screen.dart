import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/auth_service.dart';
import '../utils/validators.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_input_decoration.dart';
import '../widgets/primary_button.dart';
import 'update_password_screen.dart';

/// Langkah 2 reset password: memasukkan kode 6 digit dari email.
/// Jika kode benar, Supabase membuat sesi recovery dan layar ini diganti
/// dengan [UpdatePasswordScreen].
class VerifyResetCodeScreen extends StatefulWidget {
  const VerifyResetCodeScreen({
    super.key,
    required this.email,
    this.authService,
  });

  /// Email tujuan kode (dari layar Lupa Password).
  final String email;
  final AuthService? authService;

  @override
  State<VerifyResetCodeScreen> createState() => _VerifyResetCodeScreenState();
}

class _VerifyResetCodeScreenState extends State<VerifyResetCodeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  late final AuthService _auth = widget.authService ?? AuthService();

  bool _isVerifying = false;
  bool _isResending = false;

  bool get _isBusy => _isVerifying || _isResending;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _handleVerify() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isVerifying = true);
    try {
      await _auth.verifyRecoveryCode(
        widget.email,
        Validators.normalize(_codeController.text),
      );
      if (!mounted) return;

      // Kode sudah terpakai; ganti layar agar tidak bisa kembali ke sini.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => UpdatePasswordScreen(authService: _auth),
        ),
      );
    } on AuthException catch (e) {
      if (mounted) {
        showAppSnackBar(
          context,
          AuthService.recoveryCodeErrorMessage(e),
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, AuthService.errorMessage(e), isError: true);
      }
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  Future<void> _handleResend() async {
    setState(() => _isResending = true);
    try {
      await _auth.resetPassword(widget.email);
      if (!mounted) return;
      _codeController.clear();
      showAppSnackBar(context, 'Kode baru telah dikirim ke email Anda');
    } on AuthException catch (e) {
      // Mis. "For security purposes, you can only request this after N seconds."
      if (mounted) showAppSnackBar(context, AuthService.errorMessage(e), isError: true);
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, AuthService.errorMessage(e), isError: true);
      }
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      children: [
        AuthHeader(
          icon: Icons.mark_email_read_outlined,
          title: 'Cek Email Anda',
          subtitle: 'Kami telah mengirim kode ${Validators.otpLength} digit '
              'ke ${widget.email}. Kode hanya bisa dipakai sekali dan '
              'berlaku terbatas.',
        ),
        const SizedBox(height: 28),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('reset_code_field'),
                controller: _codeController,
                enabled: !_isBusy,
                autofocus: true,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                textInputAction: TextInputAction.done,
                // Angka besar dan renggang agar mudah dicocokkan dengan email.
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(letterSpacing: 8),
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(Validators.otpLength),
                ],
                onFieldSubmitted: (_) => _handleVerify(),
                decoration:
                    authInputDecoration('Kode Reset', Icons.pin_outlined),
                validator: Validators.validateOtpCode,
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                key: const Key('reset_code_submit_button'),
                text: 'Verifikasi Kode',
                isLoading: _isVerifying,
                onPressed: _isBusy ? null : _handleVerify,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          key: const Key('reset_code_resend_button'),
          onPressed: _isBusy ? null : _handleResend,
          child: Text(
            _isResending
                ? 'Mengirim ulang...'
                : 'Tidak menerima kode? Kirim ulang kode',
          ),
        ),
      ],
    );
  }
}
