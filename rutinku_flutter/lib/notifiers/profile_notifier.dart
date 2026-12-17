import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/profile_repository.dart';
import '../services/app_logger.dart';

/// Repository profil; diganti dengan versi palsu di tes.
final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(),
);

/// State fitur Profil (Pertemuan 4):
/// - `AsyncLoading` → initial loading / memuat ulang;
/// - `AsyncData` → profil dimuat (`ProfileData.isEmpty` = empty state);
/// - `AsyncError` → error state dengan tombol "Coba Lagi" ([retry]).
///
/// autoDispose: profil dimuat ulang setiap halaman dibuka, sehingga setelah
/// berganti akun yang tampil selalu profil akun yang login. Retry otomatis
/// Riverpod dimatikan; pengguna memilih sendiri lewat tombol "Coba Lagi".
final profileNotifierProvider =
    AsyncNotifierProvider.autoDispose<ProfileNotifier, ProfileData>(
  ProfileNotifier.new,
  retry: (retryCount, error) => null,
);

class ProfileNotifier extends AsyncNotifier<ProfileData> {
  ProfileRepository get _repository => ref.read(profileRepositoryProvider);

  @override
  Future<ProfileData> build() => ref.watch(profileRepositoryProvider).fetchProfile();

  /// Tombol "Coba Lagi" pada error state.
  Future<void> retry() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.fetchProfile);
  }

  /// Menyimpan profil (data sudah divalidasi & dinormalisasi oleh form).
  /// Melempar [Exception] berpesan jelas jika gagal; state lama tetap.
  Future<void> save(String name, String? phone) async {
    // Tetap hidup selama request berjalan walau halaman ditutup.
    final link = ref.keepAlive();
    try {
      await _repository.updateProfile(name, phone);
      state = AsyncData(ProfileData(name: name, phone: phone));
      // Sapaan di Dashboard ikut memakai nama baru.
      ref.invalidate(greetingNameProvider);
    } finally {
      link.close();
    }
  }
}

/// Nama untuk sapaan Dashboard: nama profil akun yang sedang login, atau
/// `null` jika belum diisi / belum login / gagal dimuat (sapaan tanpa nama).
/// Tidak pernah error: kegagalan dicatat ke log lalu dianggap `null`.
/// autoDispose: setelah logout & login akun lain, nama dimuat ulang.
final greetingNameProvider = FutureProvider.autoDispose<String?>((ref) async {
  try {
    final profile = await ref.read(profileRepositoryProvider).fetchProfile();
    final name = profile.name?.trim();
    return (name == null || name.isEmpty) ? null : name;
  } catch (e) {
    AppLogger.get('profil').fine('Nama sapaan tidak tersedia', e);
    return null;
  }
});

/// Sapaan sesuai jam: pagi 04.00–10.59, siang 11.00–14.59,
/// sore 15.00–17.59, malam 18.00–03.59.
String greetingFor(DateTime now) {
  final hour = now.hour;
  if (hour >= 4 && hour < 11) return 'Selamat pagi';
  if (hour >= 11 && hour < 15) return 'Selamat siang';
  if (hour >= 15 && hour < 18) return 'Selamat sore';
  return 'Selamat malam';
}

/// Baris kedua sapaan Dashboard.
String greetingHeadline(String? name) =>
    name == null ? 'Ayo bertumbuh hari ini!' : 'Ayo bertumbuh, $name!';
