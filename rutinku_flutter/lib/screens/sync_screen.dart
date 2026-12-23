import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/auto_sync_notifier.dart';
import '../notifiers/sync_notifier.dart';
import '../notifiers/today_notifier.dart';
import '../services/app_logger.dart';
import '../theme/app_palette.dart';

import '../utils/habit_icon.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/page_parts.dart';
import 'login_screen.dart';

/// Cadangan rutinitas ke cloud: sinkron otomatis, lalu Backup dan Restore
/// manual beserta isi cadangan yang tersimpan sekarang.
class SyncScreen extends ConsumerStatefulWidget {
  const SyncScreen({super.key});

  @override
  ConsumerState<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen> {
  static final _log = AppLogger.get('sync');

  bool _isBackingUp = false;
  bool _isRestoring = false;

  bool get _isBusy => _isBackingUp || _isRestoring;

  @override
  void initState() {
    super.initState();
    // Memulai penarikan data cloud secara otomatis saat screen dibuka
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(syncNotifierProvider.notifier).fetchData();
    });
  }

  /// Mencatat penyebab aslinya, lalu menampilkan pesan yang bisa dibaca.
  void _showFailure(String action, Object error, StackTrace stack) {
    _log.warning('$action gagal', error, stack);
    if (!mounted) return;
    showAppSnackBar(
      context,
      '$action gagal: ${errorText(error)}',
      isError: true,
    );
  }

  Future<void> _handleBackup() async {
    setState(() => _isBackingUp = true);
    var backedUp = false;
    try {
      backedUp = await ref.read(syncNotifierProvider.notifier).backupData();
      if (backedUp) {
        unawaited(ref.read(autoSyncProvider.notifier).recordManualSync());
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        backedUp
            ? 'Backup selesai. Rutinitasmu tersimpan di cloud.'
            : 'Backup gagal. Periksa koneksi internet, lalu coba lagi.',
        isError: !backedUp,
      );
    } catch (e, s) {
      _showFailure('Backup', e, s);
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }

    // Refresh UI agar data yang baru di-backup langsung muncul dari cloud
    if (backedUp && mounted) {
      await ref.read(syncNotifierProvider.notifier).fetchData();
    }
  }

  Future<void> _handleRestore() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Restore dari Cloud?'),
        content: const Text(
          'Seluruh data kebiasaan di perangkat ini akan ditimpa dengan data '
          'dari cloud.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isRestoring = true);
    try {
      final count = await ref.read(syncNotifierProvider.notifier).restoreData();
      unawaited(ref.read(autoSyncProvider.notifier).recordManualSync());
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Restore selesai. $count kebiasaan dipulihkan dari cloud.',
      );
    } catch (e, s) {
      _showFailure('Restore', e, s);
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

  Future<void> _handleLogout() async {
    try {
      // Kirim perubahan tertunda & simpan data lokal untuk akun ini, agar
      // akun berikutnya tidak melihat rutinitas akun ini.
      await ref.read(autoSyncProvider.notifier).prepareLogout();
      await ref.read(syncRepositoryProvider).signOut();
    } catch (e, s) {
      _showFailure('Logout', e, s);
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final syncState = ref.watch(syncNotifierProvider);
    final email = ref.watch(syncRepositoryProvider).currentUserEmail;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cloud Sync'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Tarik Ulang dari Cloud',
            onPressed: () =>
                ref.read(syncNotifierProvider.notifier).fetchData(),
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Logout',
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              if (email != null) ...[
                Text('Akun terhubung', style: text.bodySmall),
                Text(email, style: text.titleMedium),
                const SizedBox(height: 14),
              ],
              _buildAutoSyncCard(),
              const SizedBox(height: 24),
              ...syncState.when(
                data: (habits) =>
                    habits.isEmpty ? [_buildEmpty()] : _buildCloudHabits(habits),
                loading: () => [_buildLoading()],
                error: (error, _) => [
                  StateMessage.error(
                    icon: Icons.warning_amber_rounded,
                    message: errorText(error),
                    onRetry: () =>
                        ref.read(syncNotifierProvider.notifier).retry(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      // Backup selalu bisa ditekan: saat kosong, berhasil, memuat, atau gagal.
      bottomNavigationBar: _buildBackupBar(),
    );
  }

  static String _formatTime(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)} ${two(t.hour)}:${two(t.minute)}';
  }

  /// Status sinkron otomatis, sakelarnya, dan "Sinkronkan sekarang".
  Widget _buildAutoSyncCard() {
    final p = AppPalette.of(context);
    final sync = ref.watch(autoSyncProvider);
    final last = sync.lastSyncedAt;
    final (IconData icon, Color color, String status) = switch (sync.status) {
      AutoSyncStatus.notLoggedIn => (
          Icons.cloud_off_outlined,
          p.muted,
          'Login untuk menyinkronkan data',
        ),
      AutoSyncStatus.off => (
          Icons.cloud_off_outlined,
          p.muted,
          'Mati · gunakan Backup / Restore manual',
        ),
      AutoSyncStatus.pending => (
          Icons.schedule,
          p.warning,
          'Perubahan menunggu untuk dikirim',
        ),
      AutoSyncStatus.syncing => (
          Icons.sync,
          p.warning,
          'Sedang menyinkronkan',
        ),
      AutoSyncStatus.synced => (
          Icons.cloud_done_outlined,
          p.success,
          last == null ? 'Aktif' : 'Aktif · terakhir ${_formatTime(last)}',
        ),
      AutoSyncStatus.error => (
          Icons.cloud_off_outlined,
          p.danger,
          'Gagal terhubung, akan dicoba lagi otomatis',
        ),
      AutoSyncStatus.conflict => (
          Icons.sync_problem_outlined,
          p.danger,
          'Perlu dipilih: data HP dan cloud berbeda',
        ),
    };
    final canSyncNow = sync.enabled &&
        (sync.status == AutoSyncStatus.synced ||
            sync.status == AutoSyncStatus.pending ||
            sync.status == AutoSyncStatus.error);

    return AppPanel(
      key: const Key('auto_sync_card'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            key: const Key('auto_sync_switch'),
            secondary: Icon(icon, color: color),
            title: const Text('Sinkron otomatis'),
            subtitle: Text(status, key: const Key('auto_sync_status_text')),
            value: sync.enabled,
            onChanged: (value) =>
                ref.read(autoSyncProvider.notifier).setEnabled(value),
          ),
          if (sync.status == AutoSyncStatus.conflict)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Text(
                'Tekan Backup untuk memakai data HP, atau Restore untuk '
                'memakai data cloud. Setelah itu sinkron otomatis berjalan '
                'lagi.',
                key: const Key('auto_sync_conflict_text'),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: p.danger),
              ),
            ),
          if (canSyncNow)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 6),
                child: TextButton.icon(
                  key: const Key('auto_sync_now'),
                  icon: const Icon(Icons.sync, size: 18),
                  label: const Text('Sinkronkan sekarang'),
                  onPressed: () =>
                      ref.read(autoSyncProvider.notifier).syncNow(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoading() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Menyinkronkan data...',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );

  Widget _buildEmpty() => StateMessage(
        figure: Icon(
          Icons.cloud_off_rounded,
          size: 44,
          color: AppPalette.of(context).muted,
        ),
        title: 'Data di cloud masih kosong',
        message: 'Belum ada kebiasaan yang di-backup ke akun ini. Tekan '
            'Backup di bawah untuk menyimpan data dari HP ini.',
      );

  List<Widget> _buildCloudHabits(List<HabitModel> habits) {
    final p = AppPalette.of(context);
    final today = ref.watch(todayProvider);
    return [
      SectionTitle(
        'Isi cadangan',
        detail: '${habits.length} rutinitas tersimpan di cloud',
      ),
      const SizedBox(height: 10),
      AppPanel(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final habit in habits) ...[
              if (habit != habits.first)
                const Divider(indent: 56, endIndent: 16),
              ListTile(
                leading: Icon(habitIconFor(habit.title, habit.category)),
                title: Text(habit.title),
                subtitle: Text(
                  [
                    habit.scheduleLabel,
                    if (habit.category?.isNotEmpty ?? false) habit.category!,
                  ].join(', '),
                ),
                trailing: habit.isCompletedOn(today)
                    ? Icon(
                        Icons.check_rounded,
                        color: p.success,
                        semanticLabel: 'Selesai hari ini',
                      )
                    : null,
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
      OutlinedButton.icon(
        key: const Key('sync_restore_button'),
        icon: _isRestoring
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.cloud_download_outlined, size: 20),
        label: Text(
          _isRestoring ? 'Memulihkan...' : 'Restore Cloud ke Perangkat Ini',
        ),
        onPressed: _isBusy ? null : _handleRestore,
      ),
    ];
  }

  Widget _buildBackupBar() {
    final p = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.background,
        border: Border(top: BorderSide(color: p.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: FilledButton.icon(
            key: const Key('sync_backup_button'),
            icon: _isBackingUp
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: p.ink,
                    ),
                  )
                : const Icon(Icons.cloud_upload, size: 22),
            label: Text(
              _isBackingUp ? 'Mengirim...' : 'Backup Data Lokal ke Cloud',
            ),
            onPressed: _isBusy ? null : _handleBackup,
          ),
        ),
      ),
    );
  }
}
