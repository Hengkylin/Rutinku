import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/update_problem.dart';
import '../notifiers/update_notifier.dart';
import '../theme/app_palette.dart';
import 'habit_form_parts.dart';
import 'habit_sheet.dart';

/// Lembar update aplikasi: versi baru dan catatannya, progres unduhan, izin,
/// dan pesan kegagalan. Isinya hanya mengikuti [updateProvider].
class UpdateSheet extends ConsumerStatefulWidget {
  const UpdateSheet({super.key});

  static Future<void> show(BuildContext context) async {
    final container = ProviderScope.containerOf(context, listen: false);
    await showHabitFormSheet<void>(context, const UpdateSheet());
    await container.read(updateProvider.notifier).sheetClosed();
  }

  @override
  ConsumerState<UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends ConsumerState<UpdateSheet> {
  UpdateNotifier get _notifier => ref.read(updateProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Dibuka dari Milikku tanpa update yang diketahui: langsung cek.
    if (ref.read(updateProvider).release == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifier.check();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = ref.watch(updateProvider);
    final (title, subtitle) = _heading(update);

    return SingleChildScrollView(
      key: const Key('update_sheet'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          HabitSheetHeader(title: title, subtitle: subtitle),
          const SizedBox(height: 20),
          ..._body(update),
        ],
      ),
    );
  }

  (String, String) _heading(UpdateState update) {
    final installed = update.installed;
    final current = installed == null
        ? 'Versi yang terpasang belum diketahui'
        : 'Terpasang: versi ${installed.name}'
            '${installed.build == null ? '' : ' (build ${installed.build})'}';
    final release = update.release;
    if (release != null) {
      return (
        'RutinKu ${release.version.name} tersedia',
        '$current. Unduhan ${_megabytes(release.apkSize)} MB.',
      );
    }
    return switch (update.phase) {
      UpdatePhase.upToDate => ('RutinKu sudah versi terbaru', current),
      UpdatePhase.failed => ('Update belum bisa dicek', current),
      _ => ('Mengecek update', current),
    };
  }

  List<Widget> _body(UpdateState update) => switch (update.phase) {
        UpdatePhase.idle || UpdatePhase.checking => const [
            Padding(
              key: Key('update_checking'),
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Mengecek update',
                ),
              ),
            ),
          ],
        UpdatePhase.upToDate => [
            _primary('Cek lagi', _notifier.check, key: 'update_check_again'),
            _close('Tutup'),
          ],
        UpdatePhase.available => [
            _Notes(update.release!.notes),
            const SizedBox(height: 20),
            _primary('Update sekarang', _notifier.startUpdate,
                key: 'update_start'),
            _close('Nanti'),
          ],
        UpdatePhase.needsPermission => [
            const Text(
              'Android perlu izinmu sebelum RutinKu bisa memasang update. Di '
              'halaman berikutnya, nyalakan "Izinkan dari sumber ini", lalu '
              'kembali ke sini. Jika RutinKu tertutup sendiri, buka lagi dan '
              'tekan "Update sekarang".',
              key: Key('update_permission_info'),
            ),
            const SizedBox(height: 20),
            _primary('Buka pengaturan izin', _notifier.grantPermission,
                key: 'update_grant'),
            _close('Nanti'),
          ],
        UpdatePhase.downloading => [
            _DownloadProgress(update),
            const SizedBox(height: 20),
            OutlinedButton(
              key: const Key('update_cancel'),
              onPressed: _notifier.cancelDownload,
              child: const Text('Batalkan unduhan'),
            ),
          ],
        UpdatePhase.installing => [
            const Text(
              'Konfirmasi pemasangan di dialog Android. RutinKu akan tertutup '
              'selama dipasang. Rutinitas dan akunmu tetap tersimpan.',
              key: Key('update_installing'),
            ),
            const SizedBox(height: 20),
            _primary('Tampilkan dialog lagi', _notifier.startUpdate,
                key: 'update_install_again'),
            _close('Tutup'),
          ],
        UpdatePhase.failed => _failure(update.problem!),
      };

  List<Widget> _failure(UpdateProblem problem) {
    final p = AppPalette.of(context);
    return [
      Semantics(
        liveRegion: true,
        child: Row(
          key: const Key('update_problem'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded, color: p.danger),
            const SizedBox(width: 10),
            Expanded(child: Text(problem.message)),
          ],
        ),
      ),
      const SizedBox(height: 20),
      if (problem.canRetry)
        _primary(
          switch (problem) {
            UpdateProblem.permissionDenied => 'Buka pengaturan izin',
            UpdateProblem.installCancelled => 'Pasang',
            UpdateProblem.notFound => 'Cek update',
            _ => 'Coba lagi',
          },
          _notifier.retry,
          key: 'update_retry',
        ),
      _close('Tutup'),
    ];
  }

  Widget _primary(String text, VoidCallback onPressed, {required String key}) =>
      ElevatedButton(
        key: Key(key),
        onPressed: onPressed,
        child: Text(text, textAlign: TextAlign.center),
      );

  Widget _close(String text) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: TextButton(
          key: const Key('update_close'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(text),
        ),
      );
}

/// Dihitung per satu juta byte, sama dengan yang ditampilkan Android.
int _megabytes(int bytes) => (bytes / 1000000).round();

class _Notes extends StatelessWidget {
  const _Notes(this.notes);

  final String notes;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (notes.isEmpty) {
      return Text(
        'Rilis ini tidak menyertakan catatan perubahan.',
        key: const Key('update_notes'),
        style: text.bodySmall,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('Yang berubah', style: text.titleMedium),
        ),
        const SizedBox(height: 6),
        // Catatan panjang digulir sendiri supaya tombolnya tetap terlihat.
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: SingleChildScrollView(
            primary: false,
            child: Text(
              notes,
              key: const Key('update_notes'),
              style: text.bodyMedium,
            ),
          ),
        ),
      ],
    );
  }
}

class _DownloadProgress extends StatelessWidget {
  const _DownloadProgress(this.update);

  final UpdateState update;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final total = update.release!.apkSize;
    final checking = update.received >= total;
    final status = checking
        ? 'Memeriksa berkas'
        : 'Mengunduh ${update.percent}%, ${_megabytes(update.received)} dari '
            '${_megabytes(total)} MB';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              key: const Key('update_progress'),
              value: update.progress,
              minHeight: 8,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(status, key: const Key('update_status'), style: text.titleSmall),
        const SizedBox(height: 4),
        Text(
          'Biarkan RutinKu terbuka sampai unduhan selesai.',
          style: text.bodySmall,
        ),
      ],
    );
  }
}
