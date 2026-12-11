import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifiers/profile_notifier.dart';
import '../repositories/profile_repository.dart';
import '../services/auth_service.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/profile_form.dart';
import 'log_viewer_screen.dart';
import '../theme/app_colors.dart';

/// Halaman Profil. Hanya menampilkan state dari `profileNotifierProvider`:
/// loading, error + "Coba Lagi", empty state (nama belum diisi), atau form
/// berisi data profil. Logika simpan ada di `ProfileNotifier`.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});


  /// Email akun yang login, lewat [AuthService] (layar tidak mengakses
  /// Supabase langsung). `null` jika belum login / Supabase belum siap (tes).
  String? get _currentEmail {
    try {
      return AuthService().currentUser?.email;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileState = ref.watch(profileNotifierProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Profil Saya',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        backgroundColor: AppColors.navy,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildAccountCard(_currentEmail),
                  const SizedBox(height: 20),
                  profileState.when(
                    loading: _buildLoading,
                    error: (error, _) => _buildError(ref, error),
                    data: (profile) => _buildForm(context, profile),
                  ),
                  const SizedBox(height: 20),
                  _buildLogEntry(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // 1. Initial loading
  Widget _buildLoading() {
    return const Padding(
      key: Key('profile_loading'),
      padding: EdgeInsets.symmetric(vertical: 48),
      child: Center(child: CircularProgressIndicator()),
    );
  }

  // 4. Error state + retry
  Widget _buildError(WidgetRef ref, Object error) {
    return _card(
      key: const Key('profile_error_state'),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, color: Colors.red, size: 44),
          const SizedBox(height: 12),
          Text(
            errorText(error),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.slate600),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            key: const Key('profile_retry_button'),
            onPressed: () =>
                ref.read(profileNotifierProvider.notifier).retry(),
            icon: const Icon(Icons.refresh),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  // 2. Data dimuat & 3. Empty state (nama belum diisi) + 5/6. form
  Widget _buildForm(BuildContext context, ProfileData profile) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (profile.isEmpty)
            Container(
              key: const Key('profile_empty_state'),
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF9C3),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: Color(0xFF854D0E)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Profil belum diisi. Lengkapi nama agar sapaan di '
                      'aplikasi memakai namamu.',
                      style: TextStyle(color: Color(0xFF854D0E)),
                    ),
                  ),
                ],
              ),
            ),
          ProfileForm(
            initialName: profile.name,
            initialPhone: profile.phone,
            onSaveSuccess: () =>
                showAppSnackBar(context, 'Profil berhasil diperbarui!'),
          ),
        ],
      ),
    );
  }

  Widget _card({Key? key, required Widget child}) {
    return Container(
      key: key,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildAccountCard(String? email) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.lime,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person_rounded, color: AppColors.navy, size: 30),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Akun RutinKu',
                  style: TextStyle(
                    color: AppColors.lime,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email ?? 'Pengguna Lokal',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Pintu masuk ke Log Aplikasi untuk melaporkan masalah.
  Widget _buildLogEntry(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: const Key('profile_log_entry'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        leading: const Icon(Icons.receipt_long_rounded, color: AppColors.navy),
        title: const Text(
          'Log Aplikasi',
          style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
        ),
        subtitle: const Text('Lihat & salin log untuk melaporkan masalah'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const LogViewerScreen()),
        ),
      ),
    );
  }
}
