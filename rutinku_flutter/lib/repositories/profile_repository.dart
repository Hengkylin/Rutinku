import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/app_logger.dart';
import '../services/auth_service.dart';
import '../utils/error_text.dart';

/// Data profil satu akun (nama wajib, telepon opsional).
class ProfileData {
  const ProfileData({this.name, this.phone});

  final String? name;
  final String? phone;

  /// Profil dianggap kosong jika nama belum diisi (empty state di UI).
  bool get isEmpty => (name ?? '').trim().isEmpty;
}

/// Layer Data profil pengguna: hanya bertanggung jawab atas request ke
/// Supabase (tabel `users`) dan cache lokal per akun. Validasi & normalisasi
/// input dilakukan di layer UI dengan `Validators`; state layar dikelola
/// `ProfileNotifier` (Riverpod).
class ProfileRepository {
  static const String tableName = 'users';
  static const String _prefNameKey = 'rutinku_profile_name';
  static const String _prefPhoneKey = 'rutinku_profile_phone';

  /// Kode error Postgres/PostgREST saat tabel belum tersedia di skema.
  static const Set<String> _missingTableCodes = {'42P01', 'PGRST205'};
  static const Duration _simulatedDelay = Duration(milliseconds: 500);

  static const String loadErrorMessage =
      'Gagal memuat profil. Periksa koneksi internet, lalu coba lagi.';

  static final _log = AppLogger.get('profil');

  ProfileRepository({this._client});

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  /// Mengambil profil akun yang sedang login dari tabel `users`.
  /// Jika tabel belum tersedia, memakai cache lokal milik akun ini.
  /// Melempar [Exception] berpesan jelas jika gagal (mis. offline).
  Future<ProfileData> fetchProfile() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      throw Exception('Sesi login tidak ditemukan. Silakan login kembali.');
    }
    try {
      final row = await _supabase
          .from(tableName)
          .select('name, phone')
          .eq('id', userId)
          .maybeSingle();
      final profile = ProfileData(
        name: row?['name'] as String?,
        phone: row?['phone'] as String?,
      );
      await _cacheProfile(userId, profile.name, profile.phone);
      return profile;
    } on PostgrestException catch (e, s) {
      if (_isMissingTable(e)) return _cachedProfile(userId);
      _log.warning('Gagal memuat profil', e, s);
      throw Exception(loadErrorMessage);
    } catch (e, s) {
      _log.warning('Gagal memuat profil', e, s);
      throw Exception(loadErrorMessage);
    }
  }

  /// Memperbarui profil pengguna (`name` & `phone` opsional) di Supabase
  /// lalu menyimpannya ke cache lokal. Melempar [Exception] yang jelas jika gagal.
  Future<void> updateProfile(String name, String? phone) async {
    try {
      final userId = _requireUserId();
      await _sendUpdateRequest(userId, name, phone);
      await _cacheProfile(userId, name, phone);
      _log.info('Profil diperbarui');
    } catch (e, s) {
      _log.warning('Gagal memperbarui profil', e, s);
      throw Exception(saveErrorMessage(e));
    }
  }

  /// Memastikan ada sesi login aktif dan mengembalikan ID pengguna.
  String _requireUserId() {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      throw Exception(
        'Gagal memperbarui profil: sesi login tidak ditemukan. Silakan login kembali.',
      );
    }
    return user.id;
  }

  /// Request UPDATE ke tabel `users`. Jika tabel belum disiapkan, request
  /// disimulasikan dengan `Future.delayed`.
  Future<void> _sendUpdateRequest(
    String userId,
    String name,
    String? phone,
  ) async {
    try {
      await _supabase
          .from(tableName)
          .update({'name': name, 'phone': phone})
          .eq('id', userId);
    } on PostgrestException catch (e) {
      if (!_isMissingTable(e)) rethrow;
      await Future<void>.delayed(_simulatedDelay);
    }
  }

  bool _isMissingTable(PostgrestException e) =>
      _missingTableCodes.contains(e.code);

  /// Kunci cache per akun, agar profil satu akun tidak tampil di akun lain.
  static String _key(String base, String userId) => '${base}__$userId';

  Future<ProfileData> _cachedProfile(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return ProfileData(
      name: prefs.getString(_key(_prefNameKey, userId)),
      phone: prefs.getString(_key(_prefPhoneKey, userId)),
    );
  }

  /// Menyimpan profil terbaru ke `SharedPreferences` sebagai cache lokal.
  Future<void> _cacheProfile(String userId, String? name, String? phone) async {
    final prefs = await SharedPreferences.getInstance();
    if (name == null) {
      await prefs.remove(_key(_prefNameKey, userId));
    } else {
      await prefs.setString(_key(_prefNameKey, userId), name);
    }
    if (phone == null) {
      await prefs.remove(_key(_prefPhoneKey, userId));
    } else {
      await prefs.setString(_key(_prefPhoneKey, userId), phone);
    }
  }

  /// Pesan untuk pengguna saat menyimpan profil gagal. Error jaringan
  /// (mis. "ClientException with SocketException: Failed host lookup") tidak
  /// ditampilkan mentah; detail aslinya tetap tercatat di log.
  static String saveErrorMessage(Object error) {
    final text = error is AuthException ? error.message : error.toString();
    if (AuthService.isNetworkError(text)) {
      return 'Gagal menyimpan profil. ${AuthService.networkErrorMessage}';
    }
    return switch (error) {
      AuthException(:final message) =>
        'Gagal memperbarui profil (Auth): $message',
      PostgrestException(:final message) =>
        'Gagal memperbarui profil di database: $message',
      Exception() => errorText(error),
      _ => 'Gagal memperbarui profil pengguna: $error',
    };
  }
}
