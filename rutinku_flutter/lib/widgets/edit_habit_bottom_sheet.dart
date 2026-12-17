import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/habit_notifier.dart';
import '../utils/validators.dart';
import 'app_snackbar.dart';
import 'habit_form_parts.dart';
import 'habit_sheet.dart';
import 'habit_target_fields.dart';
import 'primary_button.dart';
import 'reminder_time_field.dart';
import 'schedule_days_field.dart';

class EditHabitBottomSheet extends ConsumerStatefulWidget {
  final HabitModel habit;

  /// Membuka form Edit untuk [habit] (lihat [showHabitFormSheet]).
  static Future<void> show(BuildContext context, HabitModel habit) =>
      showHabitFormSheet(context, EditHabitBottomSheet(habit: habit));

  const EditHabitBottomSheet({
    super.key,
    required this.habit,
  });

  /// Rutinitas yang boleh dipilih sebagai pemicu (habit stacking) untuk
  /// [habit]: semua kecuali dirinya sendiri dan rutinitas turunannya
  /// (anak, cucu, ...). Memilih turunan sebagai induk membuat rantai
  /// melingkar (A → B → A).
  static List<HabitModel> parentOptionsFor(
    HabitModel habit,
    List<HabitModel> all,
  ) {
    final blocked = <String>{habit.id};
    var added = true;
    while (added) {
      added = false;
      for (final h in all) {
        if (!blocked.contains(h.id) &&
            h.parentHabitId != null &&
            blocked.contains(h.parentHabitId)) {
          blocked.add(h.id);
          added = true;
        }
      }
    }
    return all.where((h) => !blocked.contains(h.id)).toList();
  }

  /// [parentId] jika masih ada di [options]; `null` jika induknya sudah
  /// dihapus (atau tidak sah). Mencegah DropdownButton menerima nilai yang
  /// tidak ada di daftarnya.
  static String? validParentId(String? parentId, List<HabitModel> options) =>
      options.any((h) => h.id == parentId) ? parentId : null;

  @override
  ConsumerState<EditHabitBottomSheet> createState() =>
      _EditHabitBottomSheetState();
}

class _EditHabitBottomSheetState extends ConsumerState<EditHabitBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _categoryController;
  late final TextEditingController _reminderController;
  late final TextEditingController _targetController;
  late final TextEditingController _unitController;
  String? _selectedParentHabitId;
  late List<int> _scheduledDays;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    // Auto-fill form dengan data rutinitas sebelumnya dari objek HabitModel
    _titleController = TextEditingController(text: widget.habit.title);
    _categoryController =
        TextEditingController(text: widget.habit.category ?? '');
    _reminderController =
        TextEditingController(text: widget.habit.reminderTime ?? '');
    _targetController =
        TextEditingController(text: widget.habit.targetValue.toString());
    _unitController = TextEditingController(text: widget.habit.unit ?? '');
    // Induk yang sudah dihapus dianggap "tidak ditautkan". Jika daftar
    // rutinitas belum termuat, nilai asli dipertahankan dan disaring di build().
    final loaded = ref.read(habitNotifierProvider).value;
    _selectedParentHabitId = loaded == null
        ? widget.habit.parentHabitId
        : EditHabitBottomSheet.validParentId(
            widget.habit.parentHabitId,
            EditHabitBottomSheet.parentOptionsFor(widget.habit, loaded),
          );
    _scheduledDays = ScheduleDaysField.initialFor(widget.habit);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _categoryController.dispose();
    _reminderController.dispose();
    _targetController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final title = Validators.normalizeHabitTitle(_titleController.text);

    try {
      await ref.read(habitNotifierProvider.notifier).updateHabit(
            widget.habit.id,
            title,
            _categoryController.text.trim(),
            _reminderController.text.trim(),
            parentHabitId: EditHabitBottomSheet.validParentId(
              _selectedParentHabitId,
              EditHabitBottomSheet.parentOptionsFor(
                widget.habit,
                ref.read(habitNotifierProvider).value ?? const [],
              ),
            ),
            targetValue: Validators.parseTargetValue(_targetController.text) ??
                Validators.minTargetValue,
            unit: Validators.normalizeOptional(_unitController.text),
            scheduledDays: _scheduledDays,
          );
      if (!mounted) return;
      // Umpan balik: konfirmasi setelah sheet tertutup (P8).
      showAppSnackBar(context, 'Perubahan "$title" disimpan');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showAppSnackBar(context, errorText(e), isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text('Hapus Kebiasaan?'),
        content: Text(
          'Apakah kamu yakin ingin menghapus "${widget.habit.title}"? Tindakan ini dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final messenger = ScaffoldMessenger.of(context);
      final habitToDelete = widget.habit;
      Navigator.pop(context); // Tutup bottom sheet

      try {
        await ref
            .read(habitNotifierProvider.notifier)
            .deleteHabit(habitToDelete.id);

        messenger.showSnackBar(
          SnackBar(
            content: Text('${habitToDelete.title} berhasil dihapus'),
            duration: const Duration(seconds: 3),
            action: SnackBarAction(
              label: 'Batal',
              onPressed: () {
                ref
                    .read(habitNotifierProvider.notifier)
                    .restoreHabit(habitToDelete);
              },
            ),
          ),
        );
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(errorText(e)),
            backgroundColor: Colors.red.shade600,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final habitState = ref.watch(habitNotifierProvider);
    // Tanpa dirinya sendiri & turunannya agar rantai tidak melingkar.
    final availableParents = EditHabitBottomSheet.parentOptionsFor(
      widget.habit,
      habitState.value ?? const [],
    );

    return SingleChildScrollView(
      // Geser daftar untuk menutup keyboard (P8: keyboard-safe).
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const HabitSheetHeader(
                overline: 'UBAH RUTINITAS',
                title: 'Edit kebiasaan',
                subtitle: 'Sesuaikan detail rutinitas agar tetap relevan dengan harimu.',
              ),
              const SizedBox(height: 24),

              // 1. Nama Kebiasaan
              const HabitFieldLabel('Nama kebiasaan'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _titleController,
                enabled: !_isSubmitting,
                decoration: habitInputDecoration(hintText: 'Contoh: Baca 10 halaman'),
                validator: Validators.validateHabitTitle,
              ),
              const SizedBox(height: 18),

              // 2. Kategori
              const HabitFieldLabel('Kategori'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _categoryController,
                enabled: !_isSubmitting,
                decoration:
                    habitInputDecoration(hintText: 'Contoh: Pengembangan diri'),
              ),
              const SizedBox(height: 18),

              // Target Harian & Satuan (Progressive Habit)
              HabitTargetFields(
                targetController: _targetController,
                unitController: _unitController,
                decoration: habitInputDecoration,
                enabled: !_isSubmitting,
              ),
              const SizedBox(height: 18),

              // 3. Tautkan dengan Rutinitas (Habit Stacking)
              const HabitFieldLabel('Tautkan dengan Rutinitas (Habit Stacking)'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                // Dibuat ulang saat daftar rutinitas berubah (mis. baru
                // termuat) agar nilai awalnya selalu ada di daftar pilihan.
                key: ValueKey('parent_${availableParents.length}'),
                initialValue: EditHabitBottomSheet.validParentId(
                  _selectedParentHabitId,
                  availableParents,
                ),
                isExpanded: true,
                decoration: habitInputDecoration(hintText: 'Pilih rutinitas pemicu'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Tidak ditautkan (Mandiri)'),
                  ),
                  ...availableParents.map(
                    (h) => DropdownMenuItem<String?>(
                      value: h.id,
                      child: Text(
                        h.title,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: _isSubmitting
                    ? null
                    : (value) {
                        setState(() {
                          _selectedParentHabitId = value;
                        });
                      },
              ),
              const SizedBox(height: 18),

              // Jadwal hari
              const HabitFieldLabel('Jadwal hari'),
              const SizedBox(height: 8),
              ScheduleDaysField(
                initialDays: _scheduledDays,
                enabled: !_isSubmitting,
                onChanged: (days) => _scheduledDays = days,
              ),
              const SizedBox(height: 18),

              // 3. Waktu Pengingat
              const HabitFieldLabel('Waktu pengingat'),
              const SizedBox(height: 8),
              ReminderTimeField(
                controller: _reminderController,
                enabled: !_isSubmitting,
                decoration: habitInputDecoration(),
              ),
              const SizedBox(height: 28),

              // Tombol Simpan Perubahan
              SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  text: 'Simpan perubahan',
                  isLoading: _isSubmitting,
                  onPressed: _submit,
                ),
              ),
              const SizedBox(height: 12),

              // Tombol Hapus Kebiasaan
              SizedBox(
                width: double.infinity,
                height: 48,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _isSubmitting ? null : _confirmDelete,
                  icon: const Icon(Icons.delete_outline, size: 20),
                  label: const Text(
                    'Hapus kebiasaan',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
