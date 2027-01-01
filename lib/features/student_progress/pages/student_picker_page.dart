import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:school_erp_app/app/routes.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/widgets/section_views.dart';
import 'package:school_erp_app/features/student_progress/bloc/student_picker_cubit.dart';
import 'package:school_erp_app/features/student_progress/repository/student_progress_repository.dart';

/// Which staff screen the picker leads to.
enum StudentProgressView { insights, portfolio }

/// Staff pick a student, then open that student's Insights or Portfolio.
class StudentPickerPage extends StatelessWidget {
  const StudentPickerPage({super.key, required this.view});

  final StudentProgressView view;

  /// Route of the screen for one student, e.g. `/students/insights/<id>`.
  static String routeFor(StudentProgressView view, String studentId) => switch (view) {
        StudentProgressView.insights => AppRoutes.studentInsights(studentId),
        StudentProgressView.portfolio => AppRoutes.studentPortfolio(studentId),
      };

  @override
  Widget build(BuildContext context) {
    final session = context.select((AuthSessionCubit c) => c.state.session);
    if (session == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return BlocProvider(
      create: (_) => StudentPickerCubit(context.read<StudentProgressRepository>(), session)..load(),
      child: _PickerView(view: view),
    );
  }
}

class _PickerView extends StatelessWidget {
  const _PickerView({required this.view});

  final StudentProgressView view;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<StudentPickerCubit>();
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(view == StudentProgressView.insights ? 'Student Insights' : 'Student Portfolio'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              onChanged: cubit.searchChanged,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Search by name, admission or roll number',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: BlocBuilder<StudentPickerCubit, StudentPickerState>(
              builder: (context, state) {
                if (state.loading) return const Center(child: CircularProgressIndicator());
                if (state.error.isNotEmpty && state.students.isEmpty) {
                  return ErrorRetryView(message: state.error, onRetry: cubit.load);
                }
                if (state.students.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: SectionEmptyText(
                      state.search.isEmpty
                          ? (context.read<AuthSessionCubit>().state.profile?.isTeacher == true
                              ? 'No students in your assigned timetable classes yet.'
                              : 'No students at your locations yet.')
                          : 'No student matches "${state.search}".',
                    ),
                  );
                }
                return NotificationListener<ScrollNotification>(
                  // Load the next page shortly before the end of the list.
                  onNotification: (notification) {
                    if (notification.metrics.extentAfter < 300) cubit.loadMore();
                    return false;
                  },
                  child: RefreshIndicator(
                    onRefresh: cubit.load,
                    child: ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        4,
                        16,
                        24 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: state.students.length + (state.loadingMore ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        if (index >= state.students.length) {
                          return const Padding(
                            padding: EdgeInsets.all(12),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final student = state.students[index];
                        return Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: theme.colorScheme.primaryContainer,
                              foregroundColor: theme.colorScheme.onPrimaryContainer,
                              child: Text(student.initials),
                            ),
                            title: Text(student.fullName),
                            subtitle: student.detailLine.isEmpty ? null : Text(student.detailLine),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push(StudentPickerPage.routeFor(view, student.id)),
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
