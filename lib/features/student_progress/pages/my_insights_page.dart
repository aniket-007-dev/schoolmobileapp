import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:school_erp_app/app/routes.dart';
import 'package:school_erp_app/core/bloc/load_cubit.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/utils/date_format.dart';
import 'package:school_erp_app/core/widgets/charts.dart';
import 'package:school_erp_app/core/widgets/section_views.dart';
import 'package:school_erp_app/core/widgets/swipe_up_back_bar.dart';
import 'package:school_erp_app/features/student_progress/data/student_progress_models.dart';
import 'package:school_erp_app/features/student_progress/repository/student_progress_repository.dart';
import 'package:school_erp_app/features/student_progress/widgets/progress_widgets.dart';

typedef MyInsightsCubit = LoadCubit<MyInsights>;

/// The logged-in student's attendance, exam results and portfolio, shown as charts.
class MyInsightsPage extends StatelessWidget {
  const MyInsightsPage({super.key, this.studentId});

  /// Null shows the signed-in student's own record; staff pass the student they picked.
  final String? studentId;

  @override
  Widget build(BuildContext context) {
    final session = context.select((AuthSessionCubit c) => c.state.session);
    if (session == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final repository = context.read<StudentProgressRepository>();
    final id = studentId;
    return BlocProvider(
      create: (_) => MyInsightsCubit(
        () => id == null ? repository.fetchMyInsights(session) : repository.fetchStudentInsights(session, id),
      )..load(),
      child: _MyInsightsView(studentId: id),
    );
  }
}

class _MyInsightsView extends StatelessWidget {
  const _MyInsightsView({required this.studentId});

  final String? studentId;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MyInsightsCubit, LoadState<MyInsights>>(
      // A failed refresh keeps the old charts and explains why in a snackbar.
      listenWhen: (prev, next) => next.hasError && next.data != null && prev.error != next.error,
      listener: (context, state) => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(state.error))),
      builder: (context, state) {
        final cubit = context.read<MyInsightsCubit>();
        final data = state.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(studentId == null ? 'My Insights' : 'Student Insights'),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: state.loading ? null : cubit.load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: switch ((data, state.loading, state.hasError)) {
            (null, true, _) => const Center(child: CircularProgressIndicator()),
            (null, _, true) => ErrorRetryView(message: state.error, onRetry: cubit.load),
            (null, _, _) => const Center(child: CircularProgressIndicator()),
            (final MyInsights insights, _, _) => RefreshIndicator(
                onRefresh: cubit.load,
                child: _InsightsBody(insights: insights, studentId: studentId),
              ),
          },
          bottomNavigationBar: SwipeUpBackBar(onBack: () => Navigator.of(context).maybePop()),
        );
      },
    );
  }
}

class _InsightsBody extends StatelessWidget {
  const _InsightsBody({required this.insights, required this.studentId});

  final MyInsights insights;
  final String? studentId;

  @override
  Widget build(BuildContext context) {
    final exams = insights.exams;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        StudentHeaderCard(student: insights.student),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                icon: Icons.how_to_reg_outlined,
                label: 'Attendance',
                value: insights.attendance.isEmpty ? '—' : formatPercent(insights.attendance.percent),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KpiTile(
                icon: Icons.grade_outlined,
                label: 'Exam average',
                value: exams.overallPercent == null ? '—' : formatPercent(exams.overallPercent!),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KpiTile(
                icon: Icons.folder_shared_outlined,
                label: 'Portfolio',
                value: '${insights.portfolioTotal}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _AttendanceSection(attendance: insights.attendance),
        const SizedBox(height: 12),
        _ExamSection(exams: exams),
        const SizedBox(height: 12),
        _PortfolioSection(
          total: insights.portfolioTotal,
          categories: insights.portfolioCategories,
          studentId: studentId,
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        child: Column(
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(height: 6),
            Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceSection extends StatelessWidget {
  const _AttendanceSection({required this.attendance});

  final AttendanceInsight attendance;

  static const _statuses = [
    ('PRESENT', 'Present'),
    ('LATE', 'Late'),
    ('HALF_DAY', 'Half day'),
    ('EXCUSED', 'Excused'),
    ('ABSENT', 'Absent'),
  ];

  static Color _statusColor(ColorScheme colors, String status) => switch (status) {
        'PRESENT' => colors.primary,
        'LATE' => colors.tertiary,
        'HALF_DAY' => colors.secondary,
        'ABSENT' => colors.error,
        _ => colors.outline,
      };

  @override
  Widget build(BuildContext context) {
    if (attendance.isEmpty) {
      return const SectionCard(
        title: 'Attendance',
        child: SectionEmptyText('No attendance has been marked for you this year yet.'),
      );
    }
    final colors = Theme.of(context).colorScheme;
    final segments = [
      for (final (status, label) in _statuses)
        ChartSegment(
          label: label,
          value: (attendance.counts[status] ?? 0).toDouble(),
          color: _statusColor(colors, status),
        ),
    ];
    return SectionCard(
      title: 'Attendance',
      subtitle: '${attendance.total} marked periods this academic year',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: DonutChart(
              segments: segments,
              centerLabel: formatPercent(attendance.percent),
              centerCaption: 'attended',
            ),
          ),
          const SizedBox(height: 14),
          ChartLegend(segments: segments),
          if (attendance.monthly.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Month by month', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            PercentBarChart(
              bars: [
                for (final month in attendance.monthly)
                  ChartBar(label: formatMonthKey(month.month), percent: month.percent),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ExamSection extends StatelessWidget {
  const _ExamSection({required this.exams});

  final ExamInsight exams;

  @override
  Widget build(BuildContext context) {
    if (exams.isEmpty) {
      return const SectionCard(
        title: 'Exam results',
        child: SectionEmptyText('Results will appear here once an exam is published.'),
      );
    }
    final theme = Theme.of(context);
    return SectionCard(
      title: 'Exam results',
      subtitle: 'Published exams only',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (exams.trend.isNotEmpty) ...[
            Text('Score in each exam', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            PercentBarChart(
              bars: [
                for (final exam in exams.trend) ChartBar(label: exam.name, percent: exam.percent),
              ],
            ),
            const SizedBox(height: 16),
          ],
          Text('By subject', style: theme.textTheme.labelLarge),
          const SizedBox(height: 10),
          for (final subject in exams.subjects)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PercentProgressRow(
                label: subject.subject,
                percent: subject.percent,
                caption: '${subject.exams} exam${subject.exams == 1 ? '' : 's'}',
              ),
            ),
        ],
      ),
    );
  }
}

class _PortfolioSection extends StatelessWidget {
  const _PortfolioSection({required this.total, required this.categories, required this.studentId});

  final int total;
  final Map<String, int> categories;
  final String? studentId;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final id = studentId;
    final openButton = Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        onPressed: () => context.push(id == null ? AppRoutes.myPortfolio : AppRoutes.studentPortfolio(id)),
        icon: const Icon(Icons.arrow_forward),
        label: Text(id == null ? 'Open my portfolio' : 'Open portfolio'),
      ),
    );
    if (total == 0) {
      return SectionCard(
        title: 'Portfolio',
        child: Column(
          children: [
            const SectionEmptyText('Achievements and activities teachers add will show here.'),
            openButton,
          ],
        ),
      );
    }
    final segments = [
      for (final category in portfolioCategories)
        ChartSegment(
          label: portfolioCategoryLabel(category),
          value: (categories[category] ?? 0).toDouble(),
          color: portfolioCategoryColor(colors, category),
        ),
    ];
    return SectionCard(
      title: 'Portfolio',
      subtitle: 'Entries teachers added, by type',
      child: Column(
        children: [
          Row(
            children: [
              DonutChart(
                segments: segments,
                centerLabel: '$total',
                centerCaption: 'entries',
                size: 120,
                strokeWidth: 14,
              ),
              const SizedBox(width: 16),
              Expanded(child: ChartLegend(segments: segments)),
            ],
          ),
          openButton,
        ],
      ),
    );
  }
}
