import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/utils/date_format.dart';
import 'package:school_erp_app/core/widgets/section_views.dart';
import 'package:school_erp_app/core/widgets/swipe_up_back_bar.dart';
import 'package:school_erp_app/features/profile/bloc/my_profile_cubit.dart';
import 'package:school_erp_app/features/profile/data/my_profile_models.dart';
import 'package:school_erp_app/features/profile/pages/edit_profile_page.dart';
import 'package:school_erp_app/features/profile/repository/profile_repository.dart';

/// The signed-in user's own information. Contact details can be edited; School records
/// (name, email, class, IDs, role) are read-only and changed by the School office.
class MyProfilePage extends StatelessWidget {
  const MyProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.select((AuthSessionCubit c) => c.state.session);
    if (session == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return BlocProvider(
      create: (_) => MyProfileCubit(context.read<ProfileRepository>(), session)..load(),
      child: const _MyProfileView(),
    );
  }
}

class _MyProfileView extends StatelessWidget {
  const _MyProfileView();

  Future<void> _openEditor(BuildContext context) async {
    final cubit = context.read<MyProfileCubit>();
    cubit.clearSaveError();
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(value: cubit, child: const EditProfilePage()),
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Profile updated.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MyProfileCubit, MyProfileState>(
      builder: (context, state) {
        final cubit = context.read<MyProfileCubit>();
        final profile = state.profile;
        final canEdit = profile != null && profile.editableFields.isNotEmpty;
        return Scaffold(
          appBar: AppBar(
            title: const Text('My Profile'),
            actions: [
              if (canEdit)
                IconButton(
                  tooltip: 'Edit profile',
                  onPressed: () => _openEditor(context),
                  icon: const Icon(Icons.edit_outlined),
                ),
            ],
          ),
          body: switch ((profile, state.loading, state.error.isNotEmpty)) {
            (null, _, true) => ErrorRetryView(message: state.error, onRetry: cubit.load),
            (null, _, _) => const Center(child: CircularProgressIndicator()),
            (final MyProfile loaded, _, _) => RefreshIndicator(
                onRefresh: cubit.load,
                child: _ProfileBody(profile: loaded, onEdit: canEdit ? () => _openEditor(context) : null),
              ),
          },
          bottomNavigationBar: SwipeUpBackBar(onBack: () => Navigator.of(context).maybePop()),
        );
      },
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({required this.profile, required this.onEdit});

  final MyProfile profile;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final student = profile.student;
    final employee = profile.employee;
    final editButton = onEdit == null
        ? null
        : TextButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit'));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _ProfileHeader(profile: profile),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Contact details',
          subtitle: 'You can update these yourself',
          trailing: editButton,
          child: _InfoList(rows: [
            ('Phone', profile.phone),
            if (!profile.isStudent) ('Alternate phone', employee['alternatePhone'] ?? ''),
            ('Address', (profile.isStudent ? student : employee)['address'] ?? ''),
          ]),
        ),
        if (profile.isStudent && student.isNotEmpty) ...[
          const SizedBox(height: 12),
          SectionCard(
            title: 'Guardian',
            trailing: editButton,
            child: _InfoList(rows: [
              ('Name', student['guardianName'] ?? ''),
              ('Phone', student['guardianPhone'] ?? ''),
              ('Email', student['guardianEmail'] ?? ''),
            ]),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'School record',
            subtitle: 'Ask the School office to change these',
            child: _InfoList(rows: [
              ('Class', [student['className'], student['section']].where((v) => (v ?? '').isNotEmpty).join(' - ')),
              ('Academic year', student['academicYear'] ?? ''),
              ('Admission no.', student['admissionNo'] ?? ''),
              ('Roll no.', student['rollNumber'] ?? ''),
              ('Date of birth', _date(student['birthDate'])),
              ('Gender', student['gender'] ?? ''),
              ('Blood group', student['bloodGroup'] ?? ''),
            ]),
          ),
        ],
        if (!profile.isStudent && employee.isNotEmpty) ...[
          const SizedBox(height: 12),
          SectionCard(
            title: 'Employment',
            subtitle: 'Ask the School office to change these',
            child: _InfoList(rows: [
              ('Employee ID', employee['employeeId'] ?? ''),
              ('Designation', employee['designation'] ?? ''),
              ('Joining date', _date(employee['joiningDate'])),
              ('Employment type', _titleCase(employee['employmentType'] ?? '')),
              ('Qualification', employee['qualification'] ?? ''),
              ('Date of birth', _date(employee['birthDate'])),
              ('Gender', employee['gender'] ?? ''),
            ]),
          ),
        ],
        const SizedBox(height: 12),
        SectionCard(
          title: 'Account',
          child: _InfoList(rows: [
            ('Email', profile.email),
            ('School', [profile.schoolName, profile.schoolCode].where((v) => v.isNotEmpty).join(' · ')),
            ('Role', profile.roles.join(', ')),
            ('Location', profile.locations.join(', ')),
          ]),
        ),
      ],
    );
  }

  static String _date(String? iso) => (iso ?? '').isEmpty ? '' : formatDisplayDate(iso!);

  /// `FULL_TIME` -> `Full time`.
  static String _titleCase(String value) {
    if (value.isEmpty) return value;
    final words = value.toLowerCase().replaceAll('_', ' ');
    return words[0].toUpperCase() + words.substring(1);
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile});

  final MyProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.onPrimaryContainer,
              child: Text(profile.initials, style: theme.textTheme.titleLarge),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(profile.fullName, style: theme.textTheme.titleLarge),
                  Text(
                    profile.isStudent ? 'Student' : (profile.roles.isNotEmpty ? profile.roles.first : 'Staff'),
                    style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
                  ),
                  Text(
                    profile.email,
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Label and value rows. An empty value shows as "Not added".
class _InfoList extends StatelessWidget {
  const _InfoList({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      children: [
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  child: Text(label, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                ),
                Expanded(
                  child: Text(
                    value.isEmpty ? 'Not added' : value,
                    style: value.isEmpty
                        ? theme.textTheme.bodyMedium?.copyWith(color: muted, fontStyle: FontStyle.italic)
                        : theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
