import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/habit_notifier.dart';
import '../notifiers/today_notifier.dart';
import 'app_snackbar.dart';
import 'edit_habit_bottom_sheet.dart';

class HabitCard extends ConsumerWidget {
  final HabitModel habit;
  final String? parentName;
  final VoidCallback onToggle;
  final VoidCallback onLongPress;
  final VoidCallback? onCaptureMoment;

  const HabitCard({
    super.key,
    required this.habit,
    this.parentName,
    required this.onToggle,
    required this.onLongPress,
    this.onCaptureMoment,
  });

  // Fungsi pembantu sementara untuk mencocokkan ikon berdasarkan teks judul
  // (Nantinya data ini sebaiknya dimasukkan ke dalam HabitModel)
  IconData _getIconData(String title) {
    final t = title.toLowerCase();
    if (t.contains('air')) return Icons.water_drop_outlined;
    if (t.contains('jalan')) return Icons.directions_walk;
    if (t.contains('tidur')) return Icons.dark_mode_outlined;
    return Icons.menu_book_outlined;
  }

  // Fungsi pembantu warna latar ikon
  Color _getIconBackgroundColor(String title) {
    final t = title.toLowerCase();
    if (t.contains('air')) return const Color(0xFFFFF1ED); // Light orange/peach
    if (t.contains('jalan')) return const Color(0xFFF0FDF4); // Light green
    if (t.contains('tidur')) return const Color(0xFFF5F3FF); // Light purple
    return const Color(0xFFEFF6FF); // Light blue
  }

  // Fungsi pembantu warna ikon
  Color _getIconColor(String title) {
    final t = title.toLowerCase();
    if (t.contains('air')) return const Color(0xFFFB923C);
    if (t.contains('jalan')) return const Color(0xFF4ADE80);
    if (t.contains('tidur')) return const Color(0xFFA78BFA);
    return const Color(0xFF60A5FA);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Semua status "hari ini" memakai todayProvider agar kartu ikut berganti
    // hari saat lewat 00:00 / aplikasi dibuka kembali (issue #4).
    final today = ref.watch(todayProvider);
    final todayRecord = habit.getRecordOn(today);
    final status = todayRecord?.status;
    final isCompleted = habit.isCompletedOn(today);
    final weeklyProgress = habit.weeklyProgressOn(today);
    final streakCount = habit.streakCountOn(today);
    final isSkipped = status == 'skipped';
    final isRest = status == 'rest';
    final todayMood = todayRecord?.mood;
    // Rutinitas berjadwal (mis. Sen/Rab/Jum) yang tidak dijadwalkan hari ini.
    final isOffToday = !habit.isScheduledOn(today) && !isCompleted;

    // Tampilkan jam pengingat yang benar-benar dijadwalkan (issue #9).
    // Tanpa pengingat, jangan tampilkan jam palsu agar pengguna tidak
    // mengira notifikasi akan muncul.
    final reminderTime = habit.reminderTime?.trim() ?? '';
    final hasReminder = reminderTime.isNotEmpty;

    // Penyesuaian warna kartu berdasarkan status hari ini
    Color cardBgColor = Colors.white;
    Color cardBorderColor = Colors.grey.shade200;
    if (isRest) {
      cardBgColor = const Color(0xFFF8FAFC);
      cardBorderColor = const Color(0xFFCBD5E1);
    } else if (isSkipped || isOffToday) {
      cardBgColor = const Color(0xFFF8FAFC);
      cardBorderColor = const Color(0xFFE2E8F0);
    }

    return GestureDetector(
      onLongPress: onLongPress, // Tahan lama untuk memunculkan aksi
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cardBorderColor, width: 1.5),
        ),
        child: Row(
          children: [
            // 1. Ikon Sebelah Kiri
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: isRest
                    ? const Color(0xFFE2E8F0)
                    : _getIconBackgroundColor(habit.title),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                isRest ? Icons.hotel_outlined : _getIconData(habit.title),
                color: isRest
                    ? const Color(0xFF64748B)
                    : _getIconColor(habit.title),
                size: 26,
              ),
            ),
            // 12 (sebelumnya 16): memberi ruang tombol check-in 48dp.
            const SizedBox(width: 12),

            // 2. Teks Judul dan Informasi
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (parentName != null && parentName!.isNotEmpty) ...[
                    Row(
                      children: [
                        Icon(
                          Icons.subdirectory_arrow_right,
                          size: 14,
                          color: Colors.grey.shade500,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Sesudah: $parentName',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          habit.title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: isCompleted || isSkipped || isRest
                                ? Colors.grey.shade500
                                : const Color(0xFF334155),
                            decoration: (isCompleted || isSkipped)
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isRest) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE2E8F0),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Libur',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                      ] else if (isSkipped) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Dilewati',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Progress mingguan
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: weeklyProgress,
                            minHeight: 4,
                            backgroundColor: Colors.grey.shade200,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              weeklyProgress >= 1.0
                                  ? const Color(0xFF22C55E)
                                  : const Color(0xFF3B82F6),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${(weeklyProgress * 100).toInt()}%',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Wrap (bukan Row) agar waktu, streak, dan mood otomatis
                  // turun ke baris baru jika ruang tidak cukup (anti overflow).
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        key: Key('habit_reminder_${habit.id}'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            hasReminder
                                ? Icons.notifications_active_outlined
                                : Icons.notifications_off_outlined,
                            size: 13,
                            color: Colors.grey.shade500,
                          ),
                          const SizedBox(width: 4),
                          // Flexible: di kolom sempit / huruf besar teks
                          // turun ke baris baru, bukan overflow.
                          Flexible(
                            child: Text(
                              hasReminder ? reminderTime : 'Tanpa pengingat',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade500,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      if (!habit.isDaily)
                        Container(
                          key: Key('habit_schedule_${habit.id}'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFFDBEAFE),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.event_repeat,
                                size: 12,
                                color: Color(0xFF2563EB),
                              ),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  isOffToday
                                      ? 'Libur hari ini · ${habit.scheduleLabel}'
                                      : habit.scheduleLabel,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF2563EB),
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (streakCount > 0) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFFFFEDD5),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('🔥', style: TextStyle(fontSize: 10)),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  '$streakCount hari',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFEA580C),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (todayMood != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3E8FF),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFFE9D5FF),
                            ),
                          ),
                          child: Text(
                            todayMood,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // Tombol Ikon Pensil (Edit)
            IconButton(
              key: Key('habit_edit_${habit.id}'),
              tooltip: 'Edit rutinitas',
              icon: Icon(
                Icons.edit,
                color: Colors.grey.shade400,
                size: 20,
              ),
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.white,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  builder: (context) => Padding(
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.of(context).viewInsets.bottom,
                    ),
                    child: EditHabitBottomSheet(habit: habit),
                  ),
                );
              },
            ),

            // Tombol Ikon Kamera (Abadikan Momen)
            Tooltip(
              message: 'Abadikan Momen',
              child: IconButton(
                key: Key('habit_camera_${habit.id}'),
                icon: Icon(
                  todayRecord?.momentImagePath != null
                      ? Icons.camera_alt
                      : Icons.camera_alt_outlined,
                  color: todayRecord?.momentImagePath != null
                      ? const Color(0xFF10B981)
                      : Colors.grey.shade400,
                  size: 22,
                ),
                onPressed: onCaptureMoment,
              ),
            ),

            // 3. Tombol Kanan: [+] untuk habit progresif, check-in untuk biasa
            if (habit.targetValue > 1)
              _buildProgressAction(context, ref, todayRecord, isCompleted)
            else
              _buildCheckInButton(isCompleted, isRest, isSkipped),
          ],
        ),
      ),
    );
  }

  /// Tombol check-in biasa (target harian = 1).
  /// Area sentuh 48×48 dp (pedoman aksesibilitas Android) dengan lingkaran
  /// 44 dp di tengah, efek riak saat diketuk, dan label untuk pembaca layar.
  Widget _buildCheckInButton(bool isCompleted, bool isRest, bool isSkipped) {
    return Semantics(
      container: true,
      button: true,
      label: isCompleted
          ? 'Batalkan selesai "${habit.title}"'
          : 'Tandai "${habit.title}" selesai',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: Key('habit_checkin_${habit.id}'),
          customBorder: const CircleBorder(),
          onTap: onToggle,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(child: _checkInCircle(isCompleted, isRest, isSkipped)),
          ),
        ),
      ),
    );
  }

  Widget _checkInCircle(bool isCompleted, bool isRest, bool isSkipped) {
    return AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isCompleted
              ? const Color(0xFFD9F99D)
              : (isRest
                  ? const Color(0xFFE2E8F0)
                  : (isSkipped
                      ? const Color(0xFFFEE2E2)
                      : Colors.grey.shade100)),
          shape: BoxShape.circle,
        ),
        child: Icon(
          isCompleted
              ? Icons.check
              : (isRest
                  ? Icons.hotel_outlined
                  : (isSkipped ? Icons.skip_next_outlined : Icons.check)),
          color: isCompleted
              ? Colors.black87
              : (isRest
                  ? const Color(0xFF475569)
                  : (isSkipped
                      ? const Color(0xFFDC2626)
                      : Colors.grey.shade400)),
          size: 22,
        ),
      );
  }

  /// Progres angka (mis. "3 / 8 gelas") + tombol [+]. Saat target tercapai,
  /// tombol [+] diganti ikon centang hijau.
  /// Koreksi salah tekan: ketuk centang hijau, atau tekan lama tombol [+],
  /// untuk mengurangi progres 1.
  Widget _buildProgressAction(
    BuildContext context,
    WidgetRef ref,
    HabitRecord? todayRecord,
    bool isCompleted,
  ) {
    final current = todayRecord?.currentValue ?? 0;
    final unit = habit.unit;
    final progressText =
        '$current / ${habit.targetValue}${unit == null ? '' : ' $unit'}';
    const doneColor = Color(0xFF22C55E);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Lebar tetap + scaleDown: satuan panjang / huruf sistem besar
        // mengecilkan teks, bukan membuat kartu overflow ke kanan (P8).
        SizedBox(
          width: 64,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              progressText,
              key: Key('habit_progress_${habit.id}'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isCompleted ? doneColor : const Color(0xFF475569),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        if (isCompleted)
          Tooltip(
            message: 'Ketuk untuk mengurangi 1',
            child: Material(
              color: doneColor,
              shape: const CircleBorder(),
              child: InkWell(
                key: Key('habit_done_${habit.id}'),
                customBorder: const CircleBorder(),
                onTap: () => _decrementProgress(context, ref),
                child: const SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(Icons.check, color: Colors.white, size: 22),
                ),
              ),
            ),
          )
        else
          // Semantics, bukan Tooltip: Tooltip juga memakai tekan lama dan
          // akan bentrok dengan tekan lama = kurangi progres.
          Semantics(
            container: true,
            button: true,
            label: 'Tambah progres "${habit.title}"',
            hint: 'Tekan lama untuk mengurangi',
            child: Material(
            color: Colors.grey.shade100,
            shape: const CircleBorder(),
            child: InkWell(
              key: Key('habit_increment_${habit.id}'),
              customBorder: const CircleBorder(),
              onTap: () => _incrementProgress(context, ref),
              onLongPress: current > 0
                  ? () => _decrementProgress(context, ref)
                  : null,
              child: const SizedBox(
                width: 48,
                height: 48,
                child: Icon(Icons.add, color: Color(0xFF1E293B), size: 22),
              ),
            ),
          ),
          ),
      ],
    );
  }

  Future<void> _incrementProgress(BuildContext context, WidgetRef ref) async {
    try {
      await ref
          .read(habitNotifierProvider.notifier)
          .incrementHabitProgress(habit.id, ref.read(todayProvider));
      if (!context.mounted) return;
      _showProgressAddedDialog(context);
    } catch (e) {
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  /// Mengurangi progres hari ini 1 (koreksi salah tekan [+]).
  Future<void> _decrementProgress(BuildContext context, WidgetRef ref) async {
    final today = ref.read(todayProvider);
    try {
      await ref
          .read(habitNotifierProvider.notifier)
          .decrementHabitProgress(habit.id, today);
      if (!context.mounted) return;
      final updated = ref
          .read(habitNotifierProvider)
          .value
          ?.where((h) => h.id == habit.id)
          .firstOrNull;
      final value = updated?.getRecordOn(today)?.currentValue ?? 0;
      final unit = habit.unit == null ? '' : ' ${habit.unit}';
      showAppSnackBar(
        context,
        'Progres dikurangi: $value / ${habit.targetValue}$unit',
      );
    } catch (e) {
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  /// Umpan balik setelah progres berhasil ditambahkan lewat tombol [+].
  void _showProgressAddedDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: const Icon(Icons.stars_rounded, color: Colors.amber, size: 56),
        title: const Text(
          'Mantap!',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Progres rutinitas "${habit.title}" berhasil ditambahkan. '
          'Teruskan konsistensimu!',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton(
            // dialogContext: menutup dialog ini, bukan rute di bawahnya.
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
  }
}
