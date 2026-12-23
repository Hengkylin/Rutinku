import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_logger.dart';
import 'session_policy.dart';

/// Pembungkus tipis untuk Supabase Auth (`GoTrueClient`).
/// [client] dapat diinjeksi (mis. mock saat pengujian); default memakai
/// `Supabase.instance.client.auth`, yang baru diakses saat dipakai.
class AuthService {
  AuthService({this._client});

  final GoTrueClient? _client;

  GoTrueClient get _auth => _client ?? Supabase.instance.client.auth;

  static final _log = AppLogger.get('auth');

  /// Pesan yang ramah pengguna untuk error saat membuka link dari email
  /// (deep link, mis. link verifikasi pendaftaran). Mengembalikan `null` jika
  /// [error] bukan berasal dari link, mis. refresh token kedaluwarsa, agar
  /// tidak ditampilkan ke pengguna.
  static String? linkErrorMessage(Object error) {
    if (error is! AuthException) return null;

    // Supabase menolak token di link: sudah lewat batas waktu, atau sudah
    // pernah dipakai (link hanya berlaku sekali / sudah ada link yang lebih baru).
    if (error.statusCode == 'otp_expired' || error.code == 'access_denied') {
      return 'Link dari email tidak valid: sudah kedaluwarsa atau sudah pernah '
          'dipakai. Link hanya bisa dipakai sekali, silakan minta link baru '
          'dan buka email yang paling baru.';
    }

    // PKCE: kode verifikasi hanya tersimpan di perangkat yang meminta link.
    if (error.message.contains('Code verifier could not be found')) {
      return 'Link harus dibuka di HP yang sama tempat Anda mendaftar atau '
          'meminta link tersebut.';
    }
    return null;
  }

  /// Pesan untuk error saat memverifikasi kode reset password.
  static String recoveryCodeErrorMessage(AuthException error) {
    if (error.code == 'otp_expired' || error.statusCode == 'otp_expired') {
      return 'Kode salah atau sudah kedaluwarsa. Periksa email terbaru, atau '
          'tekan "Kirim ulang kode".';
    }
    return errorMessage(error);
  }

  /// Pesan untuk pengguna saat koneksi ke server gagal.
  static const String networkErrorMessage =
      'Tidak dapat terhubung ke server. Periksa koneksi internet, lalu coba '
      'lagi.';

  static const _wrongLogin = 'Email atau password salah.';
  static const _emailTaken =
      'Email ini sudah terdaftar. Silakan login, atau pakai "Lupa Password?".';
  static const _emailNotConfirmed =
      'Email belum diverifikasi. Buka link verifikasi di email, lalu login '
      'lagi.';
  static const _tooManyEmails =
      'Terlalu banyak email dikirim. Tunggu beberapa saat, lalu coba lagi.';
  static const _samePassword =
      'Password baru harus berbeda dari password lama.';

  /// Terjemahan error Supabase yang sering ditemui, menurut `code`.
  static const _messagesByCode = {
    'invalid_credentials': _wrongLogin,
    'email_not_confirmed': _emailNotConfirmed,
    'user_already_exists': _emailTaken,
    'email_exists': _emailTaken,
    'over_email_send_rate_limit': _tooManyEmails,
    'over_request_rate_limit':
        'Terlalu banyak percobaan. Tunggu beberapa saat, lalu coba lagi.',
    'same_password': _samePassword,
    'weak_password': 'Password terlalu lemah. Pakai yang lebih panjang.',
    'session_expired': 'Sesi sudah berakhir. Silakan login lagi.',
  };

  /// Cadangan untuk respons tanpa `code`, menurut potongan pesannya.
  static const _messagesByText = {
    'invalid login credentials': _wrongLogin,
    'email not confirmed': _emailNotConfirmed,
    'already registered': _emailTaken,
    'email rate limit exceeded': _tooManyEmails,
    'should be different from the old password': _samePassword,
  };

  /// Pesan ramah untuk error apa pun dari aksi auth. Error jaringan
  /// (mis. "ClientException with SocketException: Failed host lookup") dan
  /// error Supabase yang umum diterjemahkan; error Supabase lain tetap
  /// memakai pesannya. Detail aslinya tetap tercatat di log lewat `_traced`.
  static String errorMessage(Object error) {
    final text = error is AuthException ? error.message : error.toString();
    if (isNetworkError(text)) return networkErrorMessage;
    if (error is! AuthException) return 'Terjadi kesalahan: $error';

    final byCode = _messagesByCode[error.code];
    if (byCode != null) return byCode;
    final lower = text.toLowerCase();
    for (final entry in _messagesByText.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return text;
  }

  /// `true` jika teks error menandakan perangkat tidak bisa mencapai server.
  static bool isNetworkError(String text) {
    const markers = [
      'SocketException',
      'Failed host lookup',
      'ClientException',
      'Connection refused',
      'Connection reset',
      'Network is unreachable',
      'TimeoutException',
    ];
    return markers.any(text.contains);
  }

  User? get currentUser => _auth.currentUser;

  /// Perubahan status auth dari Supabase (signedIn, passwordRecovery, dst.).
  Stream<AuthState> get onAuthStateChange => _auth.onAuthStateChange;

  /// Login; jika berhasil, awal sesi dicatat untuk batas umur sesi
  /// ([SessionPolicy], logout otomatis setelah 7 hari).
  Future<AuthResponse> login(String email, String password) async {
    final response = await _traced(
      'Login ${AppLogger.maskEmail(email)}',
      () => _auth.signInWithPassword(email: email, password: password),
    );
    if (response.session != null) {
      await SessionPolicy.markStarted(DateTime.now());
    }
    return response;
  }

  Future<AuthResponse> register(String email, String password) {
    return _traced(
      'Registrasi ${AppLogger.maskEmail(email)}',
      () => _auth.signUp(email: email, password: password),
    );
  }

  /// Mengirim email reset password. Template email "Reset Password" di
  /// Supabase berisi kode 6 digit (`{{ .Token }}`), bukan link, sehingga
  /// tidak bisa "terpakai" oleh pemindai keamanan email.
  Future<void> resetPassword(String email) {
    return _traced(
      'Kirim kode reset ke ${AppLogger.maskEmail(email)}',
      () => _auth.resetPasswordForEmail(email),
    );
  }

  /// Memverifikasi kode reset dari email. Jika benar, Supabase membuat sesi
  /// recovery (pengguna login) sehingga password baru bisa disimpan.
  Future<void> verifyRecoveryCode(String email, String code) async {
    await _traced(
      'Verifikasi kode reset ${AppLogger.maskEmail(email)}',
      () => _auth.verifyOTP(email: email, token: code, type: OtpType.recovery),
    );
    await SessionPolicy.markStarted(DateTime.now());
  }

  /// Mengganti password pengguna yang sedang login (termasuk sesi recovery
  /// dari kode reset password).
  Future<void> updatePassword(String newPassword) {
    return _traced(
      'Ganti password',
      () => _auth.updateUser(UserAttributes(password: newPassword)),
    );
  }

  /// Logout: token dihapus dari perangkat dan catatan sesi dibersihkan.
  Future<void> logout() async {
    try {
      await _traced('Logout', () => _auth.signOut());
    } finally {
      await SessionPolicy.clear();
    }
  }

  /// Menjalankan [run] dan mencatat hasilnya. Error selalu berupa Future
  /// yang gagal (bukan throw sinkron) lalu diteruskan ke pemanggil.
  /// Jangan menaruh password/kode OTP di [action].
  Future<T> _traced<T>(String action, Future<T> Function() run) async {
    try {
      final result = await run();
      _log.info('$action: berhasil');
      return result;
    } catch (e, s) {
      // Stack trace AuthException tidak membantu; cukup pesannya.
      _log.warning('$action: gagal', e, e is AuthException ? null : s);
      rethrow;
    }
  }
}
