import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/habit_notifier.dart';
import '../notifiers/today_notifier.dart';
import '../services/notification_service.dart';
import '../theme/app_palette.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/blocks/block_figure.dart';
import '../widgets/default_reminder_picker.dart';
import '../widgets/edit_habit_bottom_sheet.dart';
import '../widgets/page_parts.dart';

/// Halaman Pengingat (dibuka dari ikon lonceng di Dashboard).
///
/// Menampilkan rutinitas yang punya jam pengingat beserta statusnya hari
/// ini, rutinitas yang belum punya pengingat (ketuk untuk mengaturnya), dan
/// tombol untuk memeriksa izin notifikasi.
class ReminderScreen extends ConsumerWidget {
  const ReminderScreen({super.key, this.notificationService});

  /// Dapat diganti di tes; default singleton NotificationService.
  final NotificationService? notificationService;

  /// "HH:mm" -> menit sejak 00:00; `null` jika format tidak valid.
  static int? minutesOf(String? time) {
    final parts = (time ?? '').trim().split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0].trim());
    final m = int.tryParse(parts[1].trim());
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return h * 60 + m;
  }

  /// Hari terjadwal berikutnya setelah [now]: "besok" atau nama hari
  /// singkat (mis. "Rab") untuk rutinitas dengan jadwal hari tertentu.
  static String nextDayLabel(HabitModel habit, DateTime now) {
    for (var k = 1; k <= 7; k++) {
      final day = DateTime(now.year, now.month, now.day + k);
      if (habit.isScheduledOn(day)) {
        return k == 1 ? 'besok' : HabitModel.dayShortNames[day.weekday - 1];
      }
    }
    return 'besok';
  }

  /// Status pengingat sebuah rutinitas pada waktu [now].
  static String statusOf(HabitModel habit, DateTime now) {
    final time = habit.reminderTime!.trim();
    final next = nextDayLabel(habit, now);
    if (!habit.isScheduledOn(now) && !habit.isCompletedOn(now)) {
      return 'Libur hari ini · berikutnya $next $time';
    }
    if (habit.isCompletedOn(now)) {
      return 'Selesai hari ini · berbunyi lagi $next $time';
    }
    if (habit.isSettledOn(now)) {
      final reason = habit.isRestOn(now) ? 'Diliburkan' : 'Dilewati';
      return '$reason hari ini · berbunyi lagi $next $time';
    }
    final minutes = minutesOf(time)!;
    if (now.hour * 60 + now.minute >= minutes) {
      return 'Sudah lewat hari ini · berikutnya $next $time';
    }
    return 'Hari ini pukul $time';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habitState = ref.watch(habitNotifierProvider);
    ref.watch(todayProvider); // gambar ulang saat hari berganti
    final now = ref.watch(clockProvider)();

    return Scaffold(
      key: const Key('reminder_screen'),
      appBar: AppBar(title: const Text('Pengingat')),
      body: habitState.when(
        loading: () => const Center(
          child: CircularProgressIndicator(semanticsLabel: 'Memuat pengingat'),
        ),
        error: (error, _) => StateMessage.error(
          message: errorText(error),
          onRetry: () => ref.read(habitNotifierProvider.notifier).retryFetch(),
        ),
        data: (habits) => Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: _buildContent(context, habits, now),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    List<HabitModel> habits,
    DateTime now,
  ) {
    final scheduled = habits
        .where((h) => minutesOf(h.reminderTime) != null)
        .toList()
      ..sort((a, b) =>
          minutesOf(a.reminderTime)!.compareTo(minutesOf(b.reminderTime)!));
    final withoutReminder =
        habits.where((h) => minutesOf(h.reminderTime) == null).toList();

    final p = AppPalette.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        if (habits.isEmpty)
          const StateMessage(
            key: Key('reminder_empty'),
            figure: BlockFigure.icon(Icons.notifications_outlined),
            title: 'Belum ada rutinitas',
            message: 'Tambahkan rutinitas di tab Tugas, lalu atur jam '
                'pengingatnya.',
          ),
        if (scheduled.isNotEmpty) ...[
          SectionTitle('Terjadwal (${scheduled.length})'),
          const SizedBox(height: 10),
          _group([
            for (final habit in scheduled)
              _ReminderTile(
                key: Key('reminder_item_${habit.id}'),
                habit: habit,
                icon: habit.isCompletedOn(now)
                    ? Icons.check_circle_outline
                    : Icons.notifications_active_outlined,
                iconColor: habit.isCompletedOn(now) ? p.success : p.ink,
                subtitle: statusOf(habit, now),
                onTap: () => EditHabitBottomSheet.show(context, habit),
              ),
          ]),
          const SizedBox(height: 24),
        ],
        if (withoutReminder.isNotEmpty) ...[
          SectionTitle('Tanpa pengingat (${withoutReminder.length})'),
          const SizedBox(height: 10),
          _group([
            for (final habit in withoutReminder)
              _ReminderTile(
                key: Key('reminder_item_${habit.id}'),
                habit: habit,
                icon: Icons.notifications_off_outlined,
                iconColor: p.muted,
                subtitle: 'Ketuk untuk mengatur jam pengingat',
                onTap: () => EditHabitBottomSheet.show(context, habit),
              ),
          ]),
          const SizedBox(height: 24),
        ],
        OutlinedButton.icon(
          key: const Key('reminder_permission_button'),
          icon: const Icon(Icons.notifications_outlined),
          label: const Text('Periksa izin notifikasi'),
          onPressed: () async {
            final granted = await (notificationService ?? NotificationService())
                .requestPermission();
            if (!context.mounted) return;
            showAppSnackBar(
              context,
              permissionMessage(granted),
              isError: granted == false,
            );
          },
        ),
        const SizedBox(height: 28),
        const SectionTitle(
          'Jam untuk rutinitas baru',
          detail: 'Terisi otomatis saat menambah rutinitas. Yang sudah ada '
              'tidak berubah.',
        ),
        const SizedBox(height: 8),
        const DefaultReminderPicker(),
      ],
    );
  }

  /// Pesan hasil pemeriksaan izin notifikasi.
  static String permissionMessage(bool? granted) => switch (granted) {
        true => 'Izin notifikasi aktif. Pengingat akan muncul sesuai jadwal.',
        false => 'Izin notifikasi ditolak, pengingat tidak akan muncul. '
            'Aktifkan di Pengaturan HP, bagian Aplikasi, RutinKu, Notifikasi.',
        null => 'Izin notifikasi sudah diperiksa. Jika notifikasi belum muncul, '
            'aktifkan di Pengaturan HP, bagian Aplikasi, RutinKu, Notifikasi.',
      };

  static Widget _group(List<Widget> tiles) => AppPanel(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final tile in tiles) ...[
              if (tile != tiles.first) const Divider(indent: 56, endIndent: 16),
              tile,
            ],
          ],
        ),
      );
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({
    super.key,
    required this.habit,
    required this.icon,
    required this.iconColor,
    required this.subtitle,
    required this.onTap,
  });

  final HabitModel habit;
  final IconData icon;
  final Color iconColor;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: iconColor),
      title: Text(habit.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle),
      trailing: Icon(Icons.chevron_right, color: AppPalette.of(context).muted),
    );
  }
}
