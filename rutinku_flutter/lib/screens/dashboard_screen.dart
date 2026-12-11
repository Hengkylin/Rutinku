import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/auto_sync_notifier.dart';
import '../notifiers/habit_notifier.dart';
import '../notifiers/profile_notifier.dart';
import '../notifiers/today_notifier.dart';
import '../widgets/add_habit_bottom_sheet.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/edit_habit_bottom_sheet.dart';
import '../widgets/habit_card.dart';
import '../widgets/reflection_bottom_sheet.dart';
import '../utils/camera_helper.dart';
import 'template_screen.dart';
import 'reminder_screen.dart';
import 'sync_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  String _getFormattedDate(DateTime now) {
    const days = [
      'SENIN',
      'SELASA',
      'RABU',
      'KAMIS',
      'JUMAT',
      'SABTU',
      'MINGGU',
    ];
    const months = [
      'JANUARI',
      'FEBRUARI',
      'MARET',
      'APRIL',
      'MEI',
      'JUNI',
      'JULI',
      'AGUSTUS',
      'SEPTEMBER',
      'OKTOBER',
      'NOVEMBER',
      'DESEMBER',
    ];
    final dayName = days[now.weekday - 1];
    final monthName = months[now.month - 1];
    return '$dayName, ${now.day} $monthName';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habitState = ref.watch(habitNotifierProvider);
    // Tanggal aktif; berganti otomatis saat lewat 00:00 / aplikasi dibuka lagi.
    final today = ref.watch(todayProvider);

    // 1. Hitung metrik dari data habits (jika data tersedia)
    final habits = habitState.value ?? [];
    // Hanya rutinitas yang dijadwalkan hari ini yang dihitung sebagai target;
    // rutinitas yang libur hari ini tetap tampil, di bawah daftar.
    final scheduledToday =
        habits.where((h) => h.isScheduledOn(today)).toList();
    final orderedHabits = [
      ...scheduledToday,
      ...habits.where((h) => !h.isScheduledOn(today)),
    ];
    final totalTargets = scheduledToday.length;
    final completedTargets = scheduledToday
        .where((h) => h.isCompletedOn(today))
        .length;
    final progressValue = totalTargets > 0
        ? completedTargets / totalTargets
        : 0.0;

    // Sapaan dihitung ulang setiap Dashboard digambar ulang (mis. setelah
    // check-in) dan saat hari berganti; nama dari profil akun yang login.
    // Bagian-bagian layar; disusun ulang sesuai ukuran layar di bawah.
    final header = Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              decoration: const BoxDecoration(
                color: Color(0xFF1E293B),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: Column(
                children: [
                  // Top Bar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Expanded: sapaan panjang / huruf besar / panel
                      // sempit turun baris, bukan overflow (P8).
                      Expanded(
                        child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${greetingFor(ref.read(clockProvider)())},',
                            key: const Key('dashboard_greeting'),
                            style: TextStyle(
                              color: Colors.grey.shade400,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            greetingHeadline(
                              ref.watch(greetingNameProvider).value,
                            ),
                            key: const Key('dashboard_greeting_name'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      ),
                      const SizedBox(width: 12),
                      Row(
                        children: [
                          Tooltip(
                            message: 'Cloud Sync',
                            child: InkWell(
                            key: const Key('dashboard_sync_button'),
                            borderRadius: BorderRadius.circular(24),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const SyncScreen(),
                                ),
                              );
                            },
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  const Icon(
                                    Icons.cloud_sync_outlined,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                  // Titik status sinkron otomatis.
                                  Positioned(
                                    top: 10,
                                    right: 10,
                                    child: _AutoSyncDot(
                                      status: ref.watch(autoSyncProvider).status,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          ),
                          const SizedBox(width: 8),
                          // Lonceng -> halaman Pengingat (sebelumnya hanya
                          // hiasan tanpa aksi).
                          Tooltip(
                            message: 'Pengingat',
                            child: InkWell(
                              key: const Key('dashboard_reminder_button'),
                              borderRadius: BorderRadius.circular(24),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const ReminderScreen(),
                                  ),
                                );
                              },
                              child: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.notifications_outlined,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Kartu Progres
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2A364A),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        // Sisi Kiri Kartu Progres
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'PROGRES HARI INI',
                                style: TextStyle(
                                  color: Color(0xFFD9F99D),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '$completedTargets dari $totalTargets',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                progressValue == 1.0 && totalTargets > 0
                                    ? 'Semua target selesai! Luar biasa! 🎉'
                                    : 'Tetap konsisten untuk mencapai targetmu!',
                                style: TextStyle(
                                  color: Colors.grey.shade400,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),

                        // Sisi Kanan Kartu: Grafik Lingkaran
                        SizedBox(
                          width: 70,
                          height: 70,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 70,
                                height: 70,
                                child: CircularProgressIndicator(
                                  value: progressValue,
                                  strokeWidth: 6,
                                  backgroundColor: Colors.white12,
                                  color: const Color(0xFFD9F99D),
                                ),
                              ),
                              Text(
                                '${(progressValue * 100).toInt()}%',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );

    final titleRow = Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _getFormattedDate(today),
                    style: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Flexible: huruf sistem besar -> turun baris (P8).
                      const Flexible(
                        child: Text(
                          'Kebiasaan hari ini',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '$totalTargets target',
                          style: const TextStyle(
                            color: Color(0xFF475569),
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );

    Widget habitList({bool shrinkWrap = false}) {
      return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: habitState.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, stack) => Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.red,
                          size: 48,
                        ),
                        const SizedBox(height: 16),
                        Text(error.toString(), textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () => ref
                              .read(habitNotifierProvider.notifier)
                              .retryFetch(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                  data: (habits) {
                    if (habits.isEmpty) {
                      return Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE2E8F0),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.checklist_rounded,
                                  size: 56,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 20),
                              const Text(
                                'Belum ada rutinitas.\nYuk, buat kebiasaan pertamamu!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1E293B),
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Tekan tombol + di pojok kanan bawah untuk memulai.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return ListView.builder(
                      key: const Key('dashboard_habit_list'),
                      shrinkWrap: shrinkWrap,
                      physics: shrinkWrap
                          ? const NeverScrollableScrollPhysics()
                          : null,
                      // Ruang bawah agar kartu terakhir tidak tertutup FAB.
                      padding: const EdgeInsets.only(bottom: 88),
                      itemCount: orderedHabits.length,
                      itemBuilder: (context, index) {
                        final habit = orderedHabits[index];
                        String? parentName;
                        if (habit.parentHabitId != null) {
                          final parentHabit = habits
                              .where((h) => h.id == habit.parentHabitId)
                              .firstOrNull;
                          parentName = parentHabit?.title;
                        }

                        return Dismissible(
                          key: Key(habit.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: Colors.red.shade400,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Icon(
                                  Icons.delete_outline,
                                  color: Colors.white,
                                  size: 24,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Hapus',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          onDismissed: (direction) {
                            _deleteHabit(context, ref, habit);
                          },
                          child: HabitCard(
                            habit: habit,
                            parentName: parentName,
                            onToggle: () =>
                                _toggleCheckIn(context, ref, habit, today),
                            onCaptureMoment: () {
                              _captureMoment(context, ref, habit);
                            },
                            onLongPress: () {
                              showModalBottomSheet(
                                context: context,
                                shape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(20),
                                  ),
                                ),
                                builder: (bottomSheetContext) {
                                  return SafeArea(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        ListTile(
                                          leading: const Icon(
                                            Icons.mood,
                                            color: Color(0xFF9333EA),
                                          ),
                                          title: const Text(
                                            'Catat Refleksi / Status',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          subtitle: const Text(
                                            'Catat mood atau liburkan rutinitas hari ini',
                                            style: TextStyle(fontSize: 12),
                                          ),
                                          onTap: () {
                                            Navigator.pop(bottomSheetContext);
                                            showModalBottomSheet(
                                              context: context,
                                              isScrollControlled: true,
                                              backgroundColor:
                                                  Colors.transparent,
                                              builder: (context) =>
                                                  ReflectionBottomSheet(
                                                    habit: habit,
                                                    date: today,
                                                  ),
                                            );
                                          },
                                        ),
                                        const Divider(height: 1),
                                        ListTile(
                                          leading: const Icon(
                                            Icons.edit,
                                            color: Colors.blue,
                                          ),
                                          title: const Text('Edit Kebiasaan'),
                                          onTap: () {
                                            Navigator.pop(bottomSheetContext);
                                            showModalBottomSheet(
                                              context: context,
                                              isScrollControlled: true,
                                              backgroundColor: Colors.white,
                                              shape:
                                                  const RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.vertical(
                                                          top: Radius.circular(
                                                            24,
                                                          ),
                                                        ),
                                                  ),
                                              builder: (context) => Padding(
                                                padding: EdgeInsets.only(
                                                  bottom: MediaQuery.of(context)
                                                      .viewInsets
                                                      .bottom,
                                                ),
                                                child: EditHabitBottomSheet(
                                                  habit: habit,
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                        ListTile(
                                          leading: const Icon(
                                            Icons.delete,
                                            color: Colors.red,
                                          ),
                                          title: const Text('Hapus Kebiasaan'),
                                          onTap: () {
                                            Navigator.pop(bottomSheetContext);
                                            _deleteHabit(context, ref, habit);
                                          },
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        );
                      },
                    );
                  },
                ),
              );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        // Layout adaptif (P8):
        // - lebar >= 600 dan pendek (HP landscape) atau lebar >= 840
        //   (tablet): dua panel, ringkasan di kiri, daftar di kanan;
        // - pendek tapi sempit (split screen): seluruh layar ikut menggulir;
        // - selain itu (HP portrait): kolom biasa, lebar maks 720.
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            // Batas tinggi ikut ukuran huruf sistem: huruf besar membuat
            // header lebih tinggi, jadi layar lebih cepat dianggap "pendek".
            final shortHeight = MediaQuery.textScalerOf(context).scale(560);
            final isShort = height < shortHeight;
            if (width >= 600 && (isShort || width >= 840)) {
              return Row(
                key: const Key('dashboard_two_pane'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: width >= 840 ? 380 : 320,
                    child: SingleChildScrollView(child: header),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [titleRow, Expanded(child: habitList())],
                    ),
                  ),
                ],
              );
            }
            if (isShort) {
              return SingleChildScrollView(
                key: const Key('dashboard_compact_scroll'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [header, titleRow, habitList(shrinkWrap: true)],
                ),
              );
            }
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [header, titleRow, Expanded(child: habitList())],
                ),
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('dashboard_add_button'),
        tooltip: 'Tambah rutinitas',
        backgroundColor: const Color(0xFFD9F99D),
        foregroundColor: Colors.black87,
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const TemplateScreen()),
          );

          if (!context.mounted) return;

          if (result is Map) {
            _showAddHabitBottomSheet(
              context,
              initialTitle: result['title'] as String?,
              initialCategory: result['category'] as String?,
            );
          } else if (result == 'custom') {
            _showAddHabitBottomSheet(context);
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showAddHabitBottomSheet(
    BuildContext context, {
    String? initialTitle,
    String? initialCategory,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: AddHabitBottomSheet(
          initialTitle: initialTitle,
          initialCategory: initialCategory,
        ),
      ),
    );
  }

  void _deleteHabit(
    BuildContext context,
    WidgetRef ref,
    HabitModel habit,
  ) async {
    try {
      await ref.read(habitNotifierProvider.notifier).deleteHabit(habit.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${habit.title} berhasil dihapus'),
            duration: const Duration(seconds: 3),
            action: SnackBarAction(
              label: 'Batal',
              onPressed: () {
                ref.read(habitNotifierProvider.notifier).restoreHabit(habit);
              },
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        showAppSnackBar(context, errorText(e), isError: true);
      }
    }
  }

  /// Check-in / batal check-in dengan umpan balik (P8): SnackBar singkat saat
  /// berhasil, SnackBar merah saat gagal (status dikembalikan oleh notifier).
  Future<void> _toggleCheckIn(
    BuildContext context,
    WidgetRef ref,
    HabitModel habit,
    DateTime today,
  ) async {
    final notifier = ref.read(habitNotifierProvider.notifier);
    try {
      await notifier.toggleCheckIn(habit.id, today);
      if (!context.mounted) return;
      final updated = ref
          .read(habitNotifierProvider)
          .value
          ?.where((h) => h.id == habit.id)
          .firstOrNull;
      final done = updated?.isCompletedOn(today) ?? false;
      showAppSnackBar(
        context,
        done
            ? '"${habit.title}" selesai hari ini ✓'
            : 'Check-in "${habit.title}" dibatalkan',
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      if (!context.mounted) return;
      showAppSnackBar(context, errorText(e), isError: true);
    }
  }

  void _captureMoment(
    BuildContext context,
    WidgetRef ref,
    HabitModel habit,
  ) async {
    final result = await CameraHelper.capture();
    if (!context.mounted) return;

    var status = result.status;
    if (status == CaptureStatus.saved) {
      try {
        await ref
            .read(habitNotifierProvider.notifier)
            .saveMomentImage(habit.id, result.path!, ref.read(todayProvider));
      } catch (_) {
        status = CaptureStatus.failed; // detail sudah dicatat HabitNotifier
      }
    }
    if (!context.mounted) return;

    final message = CameraHelper.messageFor(status, habit.title);
    switch (status) {
      case CaptureStatus.saved:
        showAppSnackBar(context, message);
      case CaptureStatus.cancelled:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            key: const Key('camera_cancelled_snackbar'),
            content: Text(message),
            duration: const Duration(seconds: 2),
          ),
        );
      case CaptureStatus.permissionDenied:
      case CaptureStatus.failed:
        showAppSnackBar(context, message, isError: true);
    }
  }
}

/// Titik kecil di ikon awan: hijau = tersinkron, oranye = menunggu/sedang
/// sinkron, merah = gagal atau perlu dipilih (konflik). Tidak tampil saat
/// sinkron otomatis mati / belum login.
class _AutoSyncDot extends StatelessWidget {
  const _AutoSyncDot({required this.status});

  final AutoSyncStatus status;

  static Color? colorFor(AutoSyncStatus status) => switch (status) {
        AutoSyncStatus.synced => const Color(0xFF22C55E),
        AutoSyncStatus.pending || AutoSyncStatus.syncing =>
          const Color(0xFFF59E0B),
        AutoSyncStatus.error || AutoSyncStatus.conflict =>
          const Color(0xFFEF4444),
        AutoSyncStatus.off || AutoSyncStatus.notLoggedIn => null,
      };

  @override
  Widget build(BuildContext context) {
    final color = colorFor(status);
    if (color == null) return const SizedBox.shrink();
    return Container(
      key: Key('auto_sync_dot_${status.name}'),
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
      ),
    );
  }
}
