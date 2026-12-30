import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/features/profile/bloc/my_profile_cubit.dart';
import 'package:school_erp_app/features/profile/data/my_profile_models.dart';

/// Edit form for the fields the user may change. Only fields listed in
/// [MyProfile.editableFields] are shown, so the form matches what the backend accepts.
/// Pops with `true` after a successful save.
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _FieldSpec {
  const _FieldSpec(this.key, this.label, {this.kind = _FieldKind.text, this.maxLength = 150});

  final String key;
  final String label;
  final _FieldKind kind;
  final int maxLength;
}

enum _FieldKind { text, phone, email, multiline }

const _fields = [
  _FieldSpec(ProfileField.phone, 'Phone', kind: _FieldKind.phone),
  _FieldSpec(ProfileField.alternatePhone, 'Alternate phone', kind: _FieldKind.phone),
  _FieldSpec(ProfileField.address, 'Address', kind: _FieldKind.multiline, maxLength: 500),
  _FieldSpec(ProfileField.guardianName, 'Guardian name'),
  _FieldSpec(ProfileField.guardianPhone, 'Guardian phone', kind: _FieldKind.phone),
  _FieldSpec(ProfileField.guardianEmail, 'Guardian email', kind: _FieldKind.email),
];

final _phonePattern = RegExp(r'^[0-9]{10}$');
final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  late final List<_FieldSpec> _visible;
  late final Map<String, TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    final profile = context.read<MyProfileCubit>().state.profile!;
    _visible = [for (final field in _fields) if (profile.canEdit(field.key)) field];
    _controllers = {
      for (final field in _visible) field.key: TextEditingController(text: profile.valueOf(field.key)),
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _scrollController.dispose();
    super.dispose();
  }

  String? _validate(_FieldSpec field, String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) {
      // The backend keeps a phone on every account, so it cannot be cleared.
      return field.key == ProfileField.phone ? 'Phone is required.' : null;
    }
    if (field.kind == _FieldKind.phone && !_phonePattern.hasMatch(value)) {
      return 'Enter exactly 10 digits without spaces or a country code.';
    }
    if (field.kind == _FieldKind.email && !_emailPattern.hasMatch(value)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) {
      // Errors can sit below the keyboard or the fold; jump back to the top of the form.
      await _scrollController.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      return;
    }
    final cubit = context.read<MyProfileCubit>();
    final ok = await cubit.save({
      for (final entry in _controllers.entries) entry.key: entry.value.text,
    });
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      await _scrollController.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<MyProfileCubit, MyProfileState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit Profile')),
          body: Form(
            key: _formKey,
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                if (state.saveError.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Material(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline, color: theme.colorScheme.onErrorContainer),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                state.saveError,
                                style: TextStyle(color: theme.colorScheme.onErrorContainer),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                for (final field in _visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: TextFormField(
                      controller: _controllers[field.key],
                      enabled: !state.saving,
                      decoration: InputDecoration(
                        labelText: field.label,
                        border: const OutlineInputBorder(),
                        counterText: '',
                      ),
                      maxLength: field.kind == _FieldKind.phone ? 10 : field.maxLength,
                      minLines: field.kind == _FieldKind.multiline ? 2 : 1,
                      maxLines: field.kind == _FieldKind.multiline ? 4 : 1,
                      keyboardType: switch (field.kind) {
                        _FieldKind.phone => TextInputType.phone,
                        _FieldKind.email => TextInputType.emailAddress,
                        _FieldKind.multiline => TextInputType.multiline,
                        _FieldKind.text => TextInputType.name,
                      },
                      inputFormatters: field.kind == _FieldKind.phone
                          ? [FilteringTextInputFormatter.digitsOnly]
                          : null,
                      validator: (value) => _validate(field, value),
                    ),
                  ),
                Text(
                  'Your name, email, class and IDs are kept by the School office. Ask them to change those.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: state.saving ? null : () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: state.saving ? null : _save,
                      child: state.saving
                          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Save'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
