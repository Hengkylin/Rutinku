import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifiers/profile_notifier.dart';
import '../notifiers/theme_mode_notifier.dart';
import '../notifiers/update_notifier.dart';
import '../repositories/profile_repository.dart';
import '../services/auth_service.dart';
import '../theme/app_palette.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/page_parts.dart';
import '../widgets/profile_form.dart';
import '../widgets/update_sheet.dart';
import 'log_viewer_screen.dart';
import 'reminder_screen.dart';
import 'sync_screen.dart';

/// Tab "Milikku": akun, tema aplikasi, profil, dan pintu ke halaman
/// pendukung. Bagian profil hanya menampilkan state dari
/// `profileNotifierProvider`: loading, error + "Coba Lagi", empty state (nama
/// belum diisi), atau form berisi data profil. Logika simpan ada di
/// `ProfileNotifier`.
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
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ScreenTitle(
                    'Milikku',
                    subtitle: _currentEmail ?? 'Belum masuk ke akun',
                    padding: const EdgeInsets.only(top: 18, bottom: 16),
                  ),
                  const _ThemePicker(),
                  const SizedBox(height: 22),
                  profileState.when(
                    loading: () => const Padding(
                      key: Key('profile_loading'),
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: CircularProgressIndicator(
                          semanticsLabel: 'Memuat profil',
                        ),
                      ),
                    ),
                    error: (error, _) => AppPanel(
                      key: const Key('profile_error_state'),
                      child: StateMessage.error(
                        message: errorText(error),
                        icon: Icons.cloud_off_rounded,
                        retryKey: const Key('profile_retry_button'),
                        onRetry: () =>
                            ref.read(profileNotifierProvider.notifier).retry(),
                      ),
                    ),
                    data: (profile) => _buildForm(context, profile),
                  ),
                  const SizedBox(height: 22),
                  _buildLinks(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, ProfileData profile) {
    final p = AppPalette.of(context);
    return AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (profile.isEmpty)
            Padding(
              key: const Key('profile_empty_state'),
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: p.warning),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Profil belum diisi. Isi nama agar sapaan di tab Tugas '
                      'memakai namamu.',
                      style: Theme.of(context).textTheme.bodyMedium,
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

  Widget _buildLinks(BuildContext context) {
    ListTile link({
      required Key key,
      required IconData icon,
      required String title,
      required String subtitle,
      required WidgetBuilder builder,
    }) =>
        ListTile(
          key: key,
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: AppPalette.of(context).muted,
          ),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: builder),
          ),
        );

    return AppPanel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          link(
            key: const Key('profile_sync_entry'),
            icon: Icons.cloud_sync_outlined,
            title: 'Cloud Sync',
            subtitle: 'Cadangkan, pulihkan, dan logout',
            builder: (_) => const SyncScreen(),
          ),
          const Divider(indent: 56, endIndent: 16),
          link(
            key: const Key('profile_reminder_entry'),
            icon: Icons.notifications_outlined,
            title: 'Pengingat',
            subtitle: 'Jam notifikasi setiap rutinitas',
            builder: (_) => const ReminderScreen(),
          ),
          const Divider(indent: 56, endIndent: 16),
          link(
            key: const Key('profile_log_entry'),
            icon: Icons.receipt_long_outlined,
            title: 'Log Aplikasi',
            subtitle: 'Lihat dan salin log untuk melaporkan masalah',
            builder: (_) => const LogViewerScreen(),
          ),
          const Divider(indent: 56, endIndent: 16),
          const _UpdateEntry(),
        ],
      ),
    );
  }
}

/// Versi terpasang dan pintu ke lembar update. Update yang sudah ditunda
/// tetap terlihat di sini.
class _UpdateEntry extends ConsumerWidget {
  const _UpdateEntry();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final update = ref.watch(updateProvider);
    final release = update.release;
    final installed = update.installed;
    return ListTile(
      key: const Key('profile_update_entry'),
      leading: const Icon(Icons.system_update_outlined),
      title: const Text('Update Aplikasi'),
      subtitle: Text(
        switch (update.phase) {
          UpdatePhase.downloading => 'Mengunduh ${update.percent}%',
          _ when release != null => 'Versi ${release.version.name} tersedia',
          _ when installed != null => 'Versi ${installed.name} terpasang',
          _ => 'Cek versi terbaru',
        },
        // Tebal dan bertanda titik: tidak dibedakan lewat warna saja.
        style: release == null
            ? null
            : TextStyle(color: p.ink, fontWeight: FontWeight.w700),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (release != null)
            Badge(
              key: const Key('profile_update_badge'),
              backgroundColor: p.warning,
              smallSize: 8,
            ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, color: p.muted),
        ],
      ),
      onTap: () => UpdateSheet.show(context),
    );
  }
}

/// Pilihan tema: ikut sistem, terang, atau gelap. Langsung berlaku.
class _ThemePicker extends ConsumerWidget {
  const _ThemePicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Tema'),
        const SizedBox(height: 10),
        SegmentedButton<ThemeMode>(
          key: const Key('profile_theme_picker'),
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: ThemeMode.system,
              icon: Icon(Icons.smartphone_outlined, size: 18),
              label: Text('Sistem'),
            ),
            ButtonSegment(
              value: ThemeMode.light,
              icon: Icon(Icons.light_mode_outlined, size: 18),
              label: Text('Terang'),
            ),
            ButtonSegment(
              value: ThemeMode.dark,
              icon: Icon(Icons.dark_mode_outlined, size: 18),
              label: Text('Gelap'),
            ),
          ],
          selected: {ref.watch(themeModeProvider)},
          onSelectionChanged: (selection) =>
              ref.read(themeModeProvider.notifier).select(selection.single),
        ),
      ],
    );
  }
}
