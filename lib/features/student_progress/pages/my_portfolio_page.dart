import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/bloc/load_cubit.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/utils/date_format.dart';
import 'package:school_erp_app/core/widgets/charts.dart';
import 'package:school_erp_app/core/widgets/section_views.dart';
import 'package:school_erp_app/core/widgets/swipe_up_back_bar.dart';
import 'package:school_erp_app/features/student_progress/bloc/portfolio_cubit.dart';
import 'package:school_erp_app/features/student_progress/data/student_progress_models.dart';
import 'package:school_erp_app/features/student_progress/repository/student_progress_repository.dart';
import 'package:school_erp_app/features/student_progress/widgets/add_portfolio_entry_sheet.dart';
import 'package:school_erp_app/features/student_progress/widgets/progress_widgets.dart';

/// A portfolio timeline with a chart of entries by type. With no [studentId] it shows the
/// signed-in student's own, read-only portfolio. Staff pass the student they picked, and can
/// add or delete entries when their role allows it.
class MyPortfolioPage extends StatelessWidget {
  const MyPortfolioPage({super.key, this.studentId});

  final String? studentId;

  @override
  Widget build(BuildContext context) {
    final session = context.select((AuthSessionCubit c) => c.state.session);
    if (session == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return BlocProvider(
      create: (_) => PortfolioCubit(context.read<StudentProgressRepository>(), session, studentId)..load(),
      child: const _MyPortfolioView(),
    );
  }
}

class _MyPortfolioView extends StatefulWidget {
  const _MyPortfolioView();

  @override
  State<_MyPortfolioView> createState() => _MyPortfolioViewState();
}

class _MyPortfolioViewState extends State<_MyPortfolioView> {
  /// Null shows every category.
  String? _category;

  void _toast(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _addEntry() async {
    final added = await showAddPortfolioEntrySheet(context, context.read<PortfolioCubit>());
    if (added && mounted) _toast('Entry added.');
  }

  Future<void> _deleteEntry(PortfolioEntry entry) async {
    final cubit = context.read<PortfolioCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete entry?'),
        content: Text('"${entry.title}" will be removed from this portfolio.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    final error = await cubit.deleteEntry(entry.id);
    if (mounted) _toast(error ?? 'Entry deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.select((AuthSessionCubit c) => c.state.profile);
    final isStaffView = context.read<PortfolioCubit>().studentId != null;
    final canAdd = isStaffView &&
        (profile?.hasAnyPermission(const ['student_portfolio:create', 'students:update']) ?? false);
    final canDelete = isStaffView &&
        (profile?.hasAnyPermission(const ['student_portfolio:delete', 'students:update']) ?? false);
    return BlocConsumer<PortfolioCubit, LoadState<MyPortfolio>>(
      listenWhen: (prev, next) => next.hasError && next.data != null && prev.error != next.error,
      listener: (context, state) => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(state.error))),
      builder: (context, state) {
        final cubit = context.read<PortfolioCubit>();
        final data = state.data;
        return Scaffold(
          floatingActionButton: canAdd && data != null
              ? FloatingActionButton.extended(
                  onPressed: _addEntry,
                  icon: const Icon(Icons.add),
                  label: const Text('Add entry'),
                )
              : null,
          appBar: AppBar(
            title: Text(isStaffView ? 'Student Portfolio' : 'My Portfolio'),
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
            (final MyPortfolio portfolio, _, _) => RefreshIndicator(
                onRefresh: cubit.load,
                child: _buildBody(context, portfolio, canDelete: canDelete),
              ),
          },
          bottomNavigationBar: SwipeUpBackBar(onBack: () => Navigator.of(context).maybePop()),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, MyPortfolio portfolio, {required bool canDelete}) {
    final colors = Theme.of(context).colorScheme;
    final visible = _category == null
        ? portfolio.entries
        : portfolio.entries.where((entry) => entry.category == _category).toList();
    final segments = [
      for (final category in portfolioCategories)
        ChartSegment(
          label: portfolioCategoryLabel(category),
          value: (portfolio.categories[category] ?? 0).toDouble(),
          color: portfolioCategoryColor(colors, category),
        ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        StudentHeaderCard(student: portfolio.student),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Entries by type',
          subtitle: 'Includes events the School adds, such as enrolment',
          child: Row(
            children: [
              DonutChart(
                segments: segments,
                centerLabel: '${portfolio.entries.length}',
                centerCaption: 'entries',
                size: 120,
                strokeWidth: 14,
              ),
              const SizedBox(width: 16),
              Expanded(child: ChartLegend(segments: segments)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: 'All (${portfolio.entries.length})',
                selected: _category == null,
                onSelected: () => setState(() => _category = null),
              ),
              for (final category in portfolioCategories)
                _FilterChip(
                  label: '${portfolioCategoryLabel(category)} (${portfolio.categories[category] ?? 0})',
                  selected: _category == category,
                  onSelected: () => setState(() => _category = category),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (visible.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: SectionEmptyText('No entries of this type yet.'),
            ),
          )
        else
          for (final entry in visible)
            _TimelineTile(
              entry: entry,
              // System events (enrolment, change requests) are not stored entries.
              onDelete: canDelete && !entry.isSystem ? () => _deleteEntry(entry) : null,
            ),
        // Keep the last entry clear of the Add entry button.
        const SizedBox(height: 72),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onSelected});

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => onSelected()),
      );
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({required this.entry, this.onDelete});

  final PortfolioEntry entry;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = portfolioCategoryColor(colors, entry.category);
    final meta = [
      formatDisplayDate(entry.eventDate),
      portfolioCategoryLabel(entry.category),
      if (entry.isSystem) 'Added by School' else if (entry.createdBy.isNotEmpty) 'By ${entry.createdBy}',
    ].join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color.withValues(alpha: 0.15),
              foregroundColor: color,
              child: Icon(portfolioCategoryIcon(entry.category), size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(meta, style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
                  if (entry.description.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(entry.description, style: theme.textTheme.bodySmall),
                  ],
                ],
              ),
            ),
            if (onDelete != null)
              IconButton(
                tooltip: 'Delete entry',
                onPressed: onDelete,
                icon: Icon(Icons.delete_outline, color: colors.error),
              ),
          ],
        ),
      ),
    );
  }
}
