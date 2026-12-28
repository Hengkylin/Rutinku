import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/habit_notifier.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../utils/date_id.dart';
import '../utils/mood.dart';
import 'app_snackbar.dart';
import 'habit_form_parts.dart';
import 'habit_sheet.dart';
import 'primary_button.dart';

/// Refleksi satu rutinitas pada satu hari: status, suasana hati, catatan.
class ReflectionBottomSheet extends ConsumerStatefulWidget {
  final HabitModel habit;
  final DateTime date;

  const ReflectionBottomSheet({
    super.key,
    required this.habit,
    required this.date,
  });

  static Future<void> show(
    BuildContext context,
    HabitModel habit,
    DateTime date,
  ) =>
      showHabitFormSheet(
        context,
        ReflectionBottomSheet(habit: habit, date: date),
      );

  @override
  ConsumerState<ReflectionBottomSheet> createState() =>
      _ReflectionBottomSheetState();
}

class _ReflectionBottomSheetState extends ConsumerState<ReflectionBottomSheet> {
  /// `null` = belum ada status (rutinitas belum dikerjakan). Tidak dipilihkan
  /// "Selesai" agar menulis catatan tidak ikut menandai rutinitas selesai.
  String? _status;

  /// Status saat sheet dibuka, untuk memberi tahu bila simpan akan
  /// menghapusnya.
  String? _initialStatus;
  String? _mood;
  late final TextEditingController _noteController;
  bool _isSaving = false;

  HabitRecord? get _record => widget.habit.getRecordOn(widget.date);

  @override
  void initState() {
    super.initState();
    final record = _record;
    _status = widget.habit.isCompletedOn(widget.date)
        ? 'completed'
        : switch (record?.status) {
            'skipped' => 'skipped',
            'rest' => 'rest',
            _ => null,
          };
    _initialStatus = _status;
    _mood = record?.mood;
    _noteController = TextEditingController(text: record?.note ?? '');
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  /// Akibat pilihan status saat disimpan.
  String get _statusHint => switch (_status) {
        'completed' => 'Dihitung selesai dan menambah hari beruntun.',
        'skipped' => 'Dihitung terlewat dan memutus hari beruntun.',
        'rest' => 'Tidak dihitung, hari beruntun tetap aman.',
        _ => switch (_initialStatus) {
            null => 'Belum dipilih. Catatan tetap bisa disimpan.',
            'completed' when widget.habit.targetValue > 1 =>
              'Tanda selesai akan dihapus dan progres kembali ke 0.',
            'completed' => 'Tanda selesai akan dihapus.',
            _ => 'Status akan dihapus. Rutinitas kembali belum dikerjakan.',
          },
      };

  Future<void> _handleSave() async {
    final note = _noteController.text.trim();
    setState(() => _isSaving = true);
    try {
      await ref.read(habitNotifierProvider.notifier).updateHabitRecord(
            widget.habit.id,
            widget.date,
            status: _status ?? 'pending',
            mood: _mood,
            clearMood: _mood == null,
            note: note.isEmpty ? null : note,
            clearNote: note.isEmpty,
          );
    } catch (e) {
      // P8: gagal menyimpan tidak lagi diam; sheet tetap terbuka.
      if (!mounted) return;
      setState(() => _isSaving = false);
      showAppSnackBar(context, errorText(e), isError: true);
      return;
    }

    if (!mounted) return;
    showAppSnackBar(
      context,
      _status == 'rest'
          ? '"${widget.habit.title}" diliburkan. Hari beruntun tidak terputus.'
          : 'Refleksi "${widget.habit.title}" disimpan',
      duration: const Duration(seconds: 2),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      // Geser untuk menutup keyboard (P8: keyboard-safe).
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HabitSheetHeader(
            title: widget.habit.title,
            subtitle: DateId.fullDate(widget.date),
          ),
          const SizedBox(height: 22),
          const HabitFieldLabel('Status'),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              emptySelectionAllowed: true,
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: 'completed',
                  icon: Icon(Icons.check_rounded, size: 18),
                  label: Text('Selesai'),
                ),
                ButtonSegment(
                  value: 'skipped',
                  icon: Icon(Icons.skip_next_outlined, size: 18),
                  label: Text('Lewati'),
                ),
                ButtonSegment(
                  value: 'rest',
                  icon: Icon(Icons.hotel_outlined, size: 18),
                  label: Text('Libur'),
                ),
              ],
              selected: {?_status},
              onSelectionChanged: _isSaving
                  ? null
                  : (selection) =>
                      setState(() => _status = selection.firstOrNull),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _statusHint,
            key: const Key('reflection_status_hint'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
          const HabitFieldLabel('Suasana hati (opsional)'),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final mood in Mood.options) ...[
                if (mood != Mood.options.first) const SizedBox(width: 8),
                Expanded(
                  child: _MoodTile(
                    mood: mood,
                    selected: _mood == mood.value,
                    onTap: _isSaving
                        ? null
                        : () => setState(
                              () => _mood =
                                  _mood == mood.value ? null : mood.value,
                            ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 20),
          const HabitFieldLabel('Catatan (opsional)'),
          const SizedBox(height: 8),
          TextField(
            key: const Key('reflection_note_field'),
            controller: _noteController,
            enabled: !_isSaving,
            minLines: 3,
            maxLines: 6,
            decoration: habitInputDecoration(
              hintText: switch (_status) {
                'skipped' => 'Apa yang membuatnya terlewat?',
                'rest' => 'Kenapa hari ini libur?',
                _ => 'Bagaimana jalannya hari ini?',
              },
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: PrimaryButton(
              key: const Key('reflection_save_button'),
              text: 'Simpan refleksi',
              isLoading: _isSaving,
              onPressed: _handleSave,
            ),
          ),
        ],
      ),
    );
  }
}

class _MoodTile extends StatelessWidget {
  const _MoodTile({
    required this.mood,
    required this.selected,
    required this.onTap,
  });

  final Mood mood;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final color = selected ? p.onPrimary : p.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? p.primary : p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(color: selected ? p.primary : p.control),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              children: [
                Icon(mood.icon, size: 28, color: color),
                const SizedBox(height: 4),
                Text(
                  mood.label,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
