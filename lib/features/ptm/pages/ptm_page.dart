import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/features/ptm/bloc/ptm_cubit.dart';
import 'package:school_erp_app/features/ptm/data/ptm_models.dart';
import 'package:school_erp_app/features/ptm/repository/ptm_repository.dart';
import 'package:school_erp_app/features/ptm/widgets/ptm_sheets.dart';

class PtmPage extends StatelessWidget {
  const PtmPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => PtmCubit(
        context.read<PtmRepository>(),
        context.read<AuthSessionCubit>(),
      )..load(),
      child: const _PtmView(),
    );
  }
}

class _PtmView extends StatelessWidget {
  const _PtmView();

  void _openSheet(BuildContext context, Widget child) {
    final cubit = context.read<PtmCubit>();
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BlocProvider.value(value: cubit, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.select((AuthSessionCubit c) => c.state.profile);
    final isStudent = profile?.isStudent == true;
    final canRecord = !isStudent && (profile?.hasPermission('ptm:meeting') == true || profile?.isCentralAdmin == true);
    final canReview = !isStudent && (profile?.hasPermission('ptm:review') == true || profile?.isCentralAdmin == true);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return BlocConsumer<PtmCubit, PtmState>(
      listenWhen: (prev, next) => prev.notice != next.notice && next.notice.isNotEmpty,
      listener: (context, state) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(state.notice)));
        context.read<PtmCubit>().clearNotice();
      },
      builder: (context, state) {
        final cubit = context.read<PtmCubit>();
        final showRequestFab = isStudent && state.activeTab == PtmTab.requests && state.myTeachers.teachers.isNotEmpty;
        final showReviewFab = canReview && state.activeTab == PtmTab.reviews && state.options.locations.isNotEmpty;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Parent-Teacher Meetings'),
                Text(
                  isStudent
                      ? 'Apply for meetings, ask questions & view feedback'
                      : 'Respond to requests, record meetings & review students',
                  style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: state.loading ? null : () => cubit.load(),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          floatingActionButton: showRequestFab
              ? Padding(
                  padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                  child: FloatingActionButton.extended(
                    onPressed: () => _openSheet(
                      context,
                      StudentPtmRequestSheet(teachers: state.myTeachers.teachers),
                    ),
                    icon: const Icon(Icons.add_comment_outlined),
                    label: const Text('New Request'),
                  ),
                )
              : showReviewFab
                  ? Padding(
                      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                      child: FloatingActionButton.extended(
                        onPressed: () => _openSheet(
                          context,
                          TeacherReviewSheet(options: state.options),
                        ),
                        icon: const Icon(Icons.rate_review_outlined),
                        label: const Text('Review Student'),
                      ),
                    )
                  : null,
          body: _buildBody(context, state, isStudent: isStudent, canRecord: canRecord, canReview: canReview),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    PtmState state, {
    required bool isStudent,
    required bool canRecord,
    required bool canReview,
  }) {
    final cubit = context.read<PtmCubit>();
    if (state.loading && state.requests.isEmpty && state.invitations.isEmpty && state.reviews.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.error.isNotEmpty && state.requests.isEmpty && state.invitations.isEmpty && state.reviews.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(state.error, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => cubit.load(), child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => cubit.load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 12, 16, 88 + MediaQuery.paddingOf(context).bottom),
        children: [
          _KpiGrid(state: state),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.forum_outlined, size: 16),
                  label: Text('Requests & Q&A (${state.requests.length})'),
                  selected: state.activeTab == PtmTab.requests,
                  onSelected: (_) => cubit.selectTab(PtmTab.requests),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.event_outlined, size: 16),
                  label: Text('Meetings (${state.invitations.length})'),
                  selected: state.activeTab == PtmTab.meetings,
                  onSelected: (_) => cubit.selectTab(PtmTab.meetings),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.rate_review_outlined, size: 16),
                  label: Text('Reviews (${state.reviews.length})'),
                  selected: state.activeTab == PtmTab.reviews,
                  onSelected: (_) => cubit.selectTab(PtmTab.reviews),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          switch (state.activeTab) {
            PtmTab.requests => _buildRequestsTab(context, state, isStudent: isStudent),
            PtmTab.meetings => _buildMeetingsTab(context, state, isStudent: isStudent, canRecord: canRecord, canReview: canReview),
            PtmTab.reviews => _buildReviewsTab(context, state, isStudent: isStudent, canReview: canReview),
          },
        ],
      ),
    );
  }

  Widget _buildRequestsTab(BuildContext context, PtmState state, {required bool isStudent}) {
    final cubit = context.read<PtmCubit>();
    final items = state.filteredRequests;
    const statuses = ['ALL', 'PENDING', 'SCHEDULED', 'ANSWERED', 'DECLINED', 'CLOSED'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final status in statuses)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(status == 'ALL' ? 'All' : status[0] + status.substring(1).toLowerCase()),
                    selected: state.statusFilter == status,
                    onSelected: (_) => cubit.setStatusFilter(status),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (isStudent && state.myTeachers.teachers.isEmpty)
          const _EmptyCard(
            icon: Icons.person_search_outlined,
            message: 'No teachers are currently linked to your class timetable.',
          ),
        if (items.isEmpty)
          _EmptyCard(
            icon: Icons.forum_outlined,
            message: isStudent
                ? 'No meeting requests or questions yet. Tap New Request to contact a teacher.'
                : 'No meeting requests or questions from your assigned students yet.',
          )
        else
          for (final req in items)
            _RequestCard(
              request: req,
              isStudent: isStudent,
              onRespond: isStudent
                  ? null
                  : () => _openSheet(context, TeacherRespondRequestSheet(request: req)),
            ),
      ],
    );
  }

  Widget _buildMeetingsTab(
    BuildContext context,
    PtmState state, {
    required bool isStudent,
    required bool canRecord,
    required bool canReview,
  }) {
    if (state.invitations.isEmpty) {
      return const _EmptyCard(
        icon: Icons.event_busy_outlined,
        message: 'No scheduled PTM invitations yet.',
      );
    }
    return Column(
      children: [
        for (final inv in state.invitations)
          _InvitationCard(
            invitation: inv,
            isStudent: isStudent,
            canRecord: canRecord,
            canReview: canReview,
            onManageBooking: isStudent && inv.bookingOpen
                ? () => _openSheet(context, PtmBookingSheet(invitation: inv))
                : null,
            onFeedback: isStudent && inv.attendance == 'PRESENT' && !inv.event.cancelled
                ? () => _openSheet(
                      context,
                      StudentFeedbackSheet(
                        title: 'Meeting Feedback',
                        initialText: inv.feedback,
                        initialConcern: inv.concern,
                        initialSatisfaction: inv.satisfaction,
                        onSubmit: (text, concern, satisfaction, _) =>
                            context.read<PtmCubit>().submitMeetingFeedback(
                                  inv.id,
                                  feedback: text,
                                  concern: concern,
                                  satisfaction: satisfaction,
                                ),
                      ),
                    )
                : null,
            onRecord: canRecord && !inv.event.cancelled
                ? () => _openSheet(context, TeacherAttendanceSheet(invitation: inv))
                : null,
            onWriteReview: canReview
                ? () => _openSheet(
                      context,
                      TeacherReviewSheet(options: state.options, invitation: inv),
                    )
                : null,
          ),
      ],
    );
  }

  Widget _buildReviewsTab(
    BuildContext context,
    PtmState state, {
    required bool isStudent,
    required bool canReview,
  }) {
    if (state.reviews.isEmpty) {
      return _EmptyCard(
        icon: Icons.rate_review_outlined,
        message: isStudent
            ? 'No teacher reviews published yet.'
            : 'No student reviews recorded yet. Tap Review Student to add one.',
      );
    }
    return Column(
      children: [
        for (final review in state.reviews)
          _ReviewCard(
            review: review,
            isStudent: isStudent,
            canReview: canReview,
            onEdit: canReview
                ? () => _openSheet(
                      context,
                      TeacherReviewSheet(options: state.options, existing: review),
                    )
                : null,
            onRespond: isStudent
                ? () => _openSheet(
                      context,
                      StudentFeedbackSheet(
                        title: 'Respond to Review',
                        initialText: review.response,
                        initialConcern: review.concern,
                        initialSatisfaction: review.satisfaction,
                        isReview: true,
                        initialAcknowledged: review.acknowledged,
                        onSubmit: (text, concern, satisfaction, acknowledged) =>
                            context.read<PtmCubit>().submitReviewFeedback(
                                  review.id,
                                  response: text,
                                  concern: concern,
                                  satisfaction: satisfaction,
                                  acknowledged: acknowledged,
                                ),
                      ),
                    )
                : null,
          ),
      ],
    );
  }
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.state});

  final PtmState state;

  @override
  Widget build(BuildContext context) {
    final cards = [
      (const Color(0xFFFDEEE0), const Color(0xFF9C5123), 'Pending', '${state.pendingRequestCount}', Icons.hourglass_empty),
      (const Color(0xFFDDF1E4), const Color(0xFF1D6242), 'Scheduled', '${state.scheduledCount}', Icons.event_available_outlined),
      (const Color(0xFFE8F1FD), const Color(0xFF245494), 'Answered', '${state.answeredCount}', Icons.mark_chat_read_outlined),
      (const Color(0xFFEDE8FA), const Color(0xFF523593), 'Reviews', '${state.reviews.length}', Icons.star_outline),
    ];
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        mainAxisExtent: 76,
      ),
      children: [
        for (final (bg, fg, label, value, icon) in cards)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: Colors.white.withValues(alpha: 0.8),
                  child: Icon(icon, size: 18, color: fg),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: fg)),
                      Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, required this.isStudent, this.onRespond});

  final PtmRequestRecord request;
  final bool isStudent;
  final VoidCallback? onRespond;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final subtitleParts = [
      if (isStudent) request.teacherName else '${request.studentName} · ${request.className}',
      if (request.subjectName.isNotEmpty) request.subjectName,
      request.isQuestion ? 'Question' : 'Meeting Request',
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  request.isQuestion ? Icons.help_outline : Icons.event_note_outlined,
                  size: 20,
                  color: colors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(request.topic, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      Text(subtitleParts.join(' · '), style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
                    ],
                  ),
                ),
                PtmStatusBadge(status: request.status),
              ],
            ),
            const SizedBox(height: 8),
            Text(request.message, style: theme.textTheme.bodyMedium),
            if (request.preferredAt.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Preferred: ${formatPtmDateTime(request.preferredAt)}',
                style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
            if (request.teacherResponse.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Teacher Response',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(request.teacherResponse, style: theme.textTheme.bodySmall),
                    if (request.meetingStartsAt.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Scheduled: ${formatPtmDateTime(request.meetingStartsAt)}'
                        '${request.meetingVenue.isNotEmpty ? ' · ${request.meetingVenue}' : ''}',
                        style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (onRespond != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonalIcon(
                  onPressed: onRespond,
                  icon: const Icon(Icons.reply_outlined, size: 18),
                  label: Text(request.teacherResponse.isEmpty ? 'Respond' : 'Update Response'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InvitationCard extends StatelessWidget {
  const _InvitationCard({
    required this.invitation,
    required this.isStudent,
    required this.canRecord,
    required this.canReview,
    this.onManageBooking,
    this.onFeedback,
    this.onRecord,
    this.onWriteReview,
  });

  final PtmInvitationRecord invitation;
  final bool isStudent;
  final bool canRecord;
  final bool canReview;
  final VoidCallback? onManageBooking;
  final VoidCallback? onFeedback;
  final VoidCallback? onRecord;
  final VoidCallback? onWriteReview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final booked = invitation.bookedStart;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isStudent ? invitation.event.title : invitation.studentName,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        isStudent
                            ? invitation.event.teacherName
                            : '${invitation.className} · ${invitation.event.title}',
                        style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                PtmStatusBadge(status: invitation.status),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${formatPtmDateTime(invitation.event.startsAt)} · ${invitation.event.venue}',
              style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
            if (booked != null)
              Text(
                'Booked slot: ${formatPtmDateTime(booked.toIso8601String())}',
                style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text('Attendance: ', style: theme.textTheme.labelSmall),
                PtmStatusBadge(status: invitation.attendance),
              ],
            ),
            if (invitation.discussion.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Discussion: ${invitation.discussion}', style: theme.textTheme.bodySmall),
            ],
            if (invitation.followUp.isNotEmpty)
              Text('Follow-up: ${invitation.followUp}', style: theme.textTheme.bodySmall),
            if (invitation.feedback.isNotEmpty)
              Text('Feedback: ${invitation.feedback}', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (onManageBooking != null)
                  FilledButton.tonal(onPressed: onManageBooking, child: const Text('Manage Booking')),
                if (onFeedback != null)
                  FilledButton.tonal(onPressed: onFeedback, child: const Text('Give Feedback')),
                if (onRecord != null)
                  FilledButton.tonal(onPressed: onRecord, child: const Text('Record Meeting')),
                if (onWriteReview != null)
                  OutlinedButton(onPressed: onWriteReview, child: const Text('Student Review')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.review,
    required this.isStudent,
    required this.canReview,
    this.onEdit,
    this.onRespond,
  });

  final PtmReviewRecord review;
  final bool isStudent;
  final bool canReview;
  final VoidCallback? onEdit;
  final VoidCallback? onRespond;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(review.subjectName, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      Text(
                        isStudent ? review.teacherName : '${review.studentName} · ${review.className}',
                        style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                PtmStatusBadge(status: review.published ? 'PUBLISHED' : 'DRAFT'),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text('${review.rating} / 5', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                if (review.score != null) ...[
                  const SizedBox(width: 12),
                  Text('Score: ${review.score}/100', style: theme.textTheme.bodySmall),
                ],
              ],
            ),
            if (review.strengths.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Strengths: ${review.strengths}', style: theme.textTheme.bodySmall),
            ],
            if (review.weakTopics.isNotEmpty)
              Text('Needs work: ${review.weakTopics}', style: theme.textTheme.bodySmall),
            if (review.suggestions.isNotEmpty)
              Text('Suggestions: ${review.suggestions}', style: theme.textTheme.bodySmall),
            if (review.goal.isNotEmpty)
              Text('Goal: ${review.goal}', style: theme.textTheme.bodySmall),
            if (review.followUp.isNotEmpty)
              Text('Follow-up: ${review.followUp}', style: theme.textTheme.bodySmall),
            if (review.response.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Student response: ${review.response}',
                style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (onEdit != null)
                  FilledButton.tonal(onPressed: onEdit, child: const Text('Update Review')),
                if (onRespond != null)
                  FilledButton.tonal(onPressed: onRespond, child: const Text('Respond')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 32, color: colors.onSurfaceVariant),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
