import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifiers/profile_notifier.dart';
import '../utils/validators.dart';
import 'app_snackbar.dart';
import 'primary_button.dart';

/// Form Profil: hanya mengurus input dan status UI (validasi & loading
/// simpan). Aturan input ada di [Validators]; penyimpanan lewat
/// `ProfileNotifier.save` → `ProfileRepository`.
class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({
    super.key,
    this.initialName,
    this.initialPhone,
    this.onSaveSuccess,
  });

  final String? initialName;
  final String? initialPhone;
  final VoidCallback? onSaveSuccess;

  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  static const _navy = Color(0xFF1E293B);

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;

  /// Loading saat submit: tombol nonaktif agar tidak terjadi double tap.
  bool _isSaving = false;

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _phoneController = TextEditingController(text: widget.initialPhone ?? '');
  }

  @override
  void didUpdateWidget(covariant ProfileForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncInitialValue(_nameController, oldWidget.initialName, widget.initialName);
    _syncInitialValue(
      _phoneController,
      oldWidget.initialPhone,
      widget.initialPhone,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  /// Memperbarui isi field saat nilai awal berubah, selama pengguna belum
  /// mengubah isi field tersebut.
  void _syncInitialValue(
    TextEditingController controller,
    String? oldValue,
    String? newValue,
  ) {
    if (newValue != oldValue && controller.text == (oldValue ?? '')) {
      controller.text = newValue ?? '';
    }
  }

  // ---------------------------------------------------------------------------
  // Aksi
  // ---------------------------------------------------------------------------

  void _setSaving(bool value) {
    if (mounted) setState(() => _isSaving = value);
  }

  Future<void> _handleSubmit() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    _setSaving(true);
    try {
      await ref.read(profileNotifierProvider.notifier).save(
            Validators.normalize(_nameController.text),
            Validators.normalizeOptional(_phoneController.text),
          );
      _setSaving(false);
      if (mounted) widget.onSaveSuccess?.call();
    } catch (e) {
      _setSaving(false);
      if (!mounted) return;
      showAppSnackBar(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTextField(
            fieldKey: const Key('profile_name_field'),
            controller: _nameController,
            label: 'Nama Lengkap',
            hint: 'Masukkan minimal ${Validators.minNameLength} karakter',
            icon: Icons.person_outline_rounded,
            validator: Validators.validateName,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            fieldKey: const Key('profile_phone_field'),
            controller: _phoneController,
            label: 'Nomor Telepon (Opsional)',
            hint: 'Contoh: 081234567890',
            icon: Icons.phone_outlined,
            validator: Validators.validatePhone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _handleSubmit(),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            key: const Key('profile_save_button'),
            text: 'Simpan',
            isLoading: _isSaving,
            onPressed: _handleSubmit,
          ),
        ],
      ),
    );
  }

  /// Satu-satunya pembuat [TextFormField] di form ini agar gaya & perilaku
  /// field tidak diduplikasi.
  Widget _buildTextField({
    required Key fieldKey,
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required FormFieldValidator<String> validator,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    ValueChanged<String>? onFieldSubmitted,
  }) {
    OutlineInputBorder border(BorderSide side) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: side,
        );

    return TextFormField(
      key: fieldKey,
      controller: controller,
      enabled: !_isSaving,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: const Color(0xFF64748B)),
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        border: border(BorderSide.none),
        focusedBorder: border(const BorderSide(color: _navy, width: 1.6)),
        errorBorder: border(BorderSide(color: Colors.red.shade400)),
        focusedErrorBorder:
            border(BorderSide(color: Colors.red.shade600, width: 1.6)),
      ),
    );
  }
}
