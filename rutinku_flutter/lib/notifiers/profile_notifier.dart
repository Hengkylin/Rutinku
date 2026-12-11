import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/profile_repository.dart';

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
    } finally {
      link.close();
    }
  }
}
