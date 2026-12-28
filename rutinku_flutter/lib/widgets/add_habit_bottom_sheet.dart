import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifiers/default_reminder_notifier.dart';
import '../notifiers/habit_notifier.dart';
import '../utils/validators.dart';
import 'app_snackbar.dart';
import 'habit_form_parts.dart';
import 'habit_sheet.dart';
import 'habit_target_fields.dart';
import 'primary_button.dart';
import 'reminder_time_field.dart';
import 'schedule_days_field.dart';

class AddHabitBottomSheet extends ConsumerStatefulWidget {
  final String? initialTitle;
  final String? initialCategory;

  const AddHabitBottomSheet({
    super.key,
    this.initialTitle,
    this.initialCategory,
  });

  /// Membuka form Tambah, opsional terisi dari templat (lihat
  /// [showHabitFormSheet]).
  static Future<void> show(
    BuildContext context, {
    String? initialTitle,
    String? initialCategory,
  }) =>
      showHabitFormSheet(
        context,
        AddHabitBottomSheet(
          initialTitle: initialTitle,
          initialCategory: initialCategory,
        ),
      );

  @override
  ConsumerState<AddHabitBottomSheet> createState() =>
      _AddHabitBottomSheetState();
}

class _AddHabitBottomSheetState extends ConsumerState<AddHabitBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _categoryController;
  late final TextEditingController _reminderController;
  final _targetController = TextEditingController(text: '1');
  final _unitController = TextEditingController();
  String? _selectedParentHabitId;
  List<int> _scheduledDays = List.of(ScheduleDaysField.allDays);
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _titleController =
        TextEditingController(text: widget.initialTitle ?? '');
    _categoryController =
        TextEditingController(text: widget.initialCategory ?? '');
    _reminderController =
        TextEditingController(text: ref.read(defaultReminderProvider) ?? '');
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
      await ref.read(habitNotifierProvider.notifier).addHabit(
            title,
            category: _categoryController.text.trim().isEmpty
                ? null
                : _categoryController.text.trim(),
            reminderTime: _reminderController.text.trim().isEmpty
                ? null
                : _reminderController.text.trim(),
            parentHabitId: _selectedParentHabitId,
            targetValue: Validators.parseTargetValue(_targetController.text) ??
                Validators.minTargetValue,
            unit: Validators.normalizeOptional(_unitController.text),
            scheduledDays: _scheduledDays,
          );
      if (!mounted) return;
      // Umpan balik: konfirmasi setelah sheet tertutup (P8).
      showAppSnackBar(context, 'Rutinitas "$title" berhasil ditambahkan');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showAppSnackBar(context, errorText(e), isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final habitState = ref.watch(habitNotifierProvider);
    final existingHabits = habitState.value ?? [];

    return SingleChildScrollView(
      // Geser daftar untuk menutup keyboard (P8: keyboard-safe).
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const HabitSheetHeader(
                title: 'Tambah kebiasaan',
                subtitle: 'Cukup isi nama. Sisanya bisa diubah kapan saja.',
              ),
              const SizedBox(height: 24),

              // 1. Nama Kebiasaan
              const HabitFieldLabel('Nama kebiasaan'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _titleController,
                enabled: !_isSubmitting,
                decoration:
                    habitInputDecoration(hintText: 'Contoh: Minum air'),
                validator: Validators.validateHabitTitle,
              ),
              const SizedBox(height: 18),

              // 2. Kategori
              const HabitFieldLabel('Kategori'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _categoryController,
                enabled: !_isSubmitting,
                decoration: habitInputDecoration(hintText: 'Contoh: Kesehatan'),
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
              const HabitFieldLabel('Dikerjakan sesudah (opsional)'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                initialValue: _selectedParentHabitId,
                isExpanded: true,
                style: Theme.of(context).textTheme.bodyLarge,
                decoration: habitInputDecoration(hintText: 'Pilih rutinitas pemicu'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Tidak ditautkan (Mandiri)'),
                  ),
                  ...existingHabits.map(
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
                onChanged: (days) => setState(() => _scheduledDays = days),
              ),
              const SizedBox(height: 18),

              // 3. Waktu Pengingat
              const HabitFieldLabel('Waktu pengingat'),
              const SizedBox(height: 8),
              ReminderTimeField(
                controller: _reminderController,
                enabled: !_isSubmitting,
                scheduledDays: _scheduledDays,
                decoration: habitInputDecoration(),
              ),
              const SizedBox(height: 28),

              // Tombol Simpan
              SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  text: 'Simpan',
                  isLoading: _isSubmitting,
                  onPressed: _submit,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
