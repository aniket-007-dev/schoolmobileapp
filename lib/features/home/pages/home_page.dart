import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:school_erp_app/app/routes.dart';
import 'package:school_erp_app/core/config/access_modules.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/auth_session_state.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/core/widgets/app_footer.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/employee_attendance/bloc/attendance_cubit.dart';
import 'package:school_erp_app/features/employee_attendance/pages/attendance_page.dart';
import 'package:school_erp_app/features/employee_attendance/repository/attendance_repository.dart';
import 'package:school_erp_app/features/home/widgets/access_profile_sheet.dart';
import 'package:school_erp_app/features/home/widgets/module_grid_card.dart';
import 'package:school_erp_app/features/home/widgets/portal_drawer.dart';

enum _HomeMode { dashboard, modules }

enum _WorkflowFilter { all, todo, ongoing, pending }

/// Landing portal screen after sign in.
/// Starts on the Dashboard view (tasks & active workflows), and tapping the Home button
/// in the bottom bar switches to the full All Modules grid & search workspace.
class HomePage extends StatefulWidget {
  const HomePage({super.key, this.initialModulesMode = false});

  final bool initialModulesMode;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  late _HomeMode _mode = widget.initialModulesMode ? _HomeMode.modules : _HomeMode.dashboard;
  AppFooterShellController? _shellController;
  AttendanceCubit? _attendanceCubit;
  Session? _attendanceSession;
  _WorkflowFilter _workflowFilter = _WorkflowFilter.all;
  bool _refreshing = false;
  String? _selectedGroupKey;
  String _searchQuery = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = AppFooterShellScope.maybeOf(context);
    if (_shellController != next) {
      _shellController?.removeListener(_syncFromShell);
      _shellController = next;
      _shellController?.addListener(_syncFromShell);
      if (_shellController != null) {
        final targetTab =
            widget.initialModulesMode ? AppFooterTab.home : AppFooterTab.dashboard;
        if (_shellController!.homeTab != targetTab && _mode == _HomeMode.dashboard) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _syncFromShell();
          });
        }
      }
    }
    _syncAttendanceCubit(context.read<AuthSessionCubit>().state);
  }

  void _syncAttendanceCubit(AuthSessionState auth) {
    final profile = auth.profile;
    final session = auth.session;
    if (profile?.isEmployee != true || session == null) {
      _attendanceCubit?.close();
      _attendanceCubit = null;
      _attendanceSession = null;
      return;
    }
    if (_attendanceCubit == null || _attendanceSession != session) {
      _attendanceCubit?.close();
      _attendanceSession = session;
      _attendanceCubit = AttendanceCubit(
        context.read<AttendanceRepository>(),
        session,
      )..load();
    }
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialModulesMode != widget.initialModulesMode) {
      final target = widget.initialModulesMode ? _HomeMode.modules : _HomeMode.dashboard;
      if (_mode != target) {
        setState(() {
          _mode = target;
          if (_mode == _HomeMode.dashboard) {
            _searchController.clear();
            _selectedGroupKey = null;
            _searchQuery = '';
          }
        });
      }
      _shellController?.setHomeTab(
        widget.initialModulesMode ? AppFooterTab.home : AppFooterTab.dashboard,
      );
    }
  }

  void _syncFromShell() {
    final controller = _shellController;
    if (controller == null || !mounted) return;
    final target =
        controller.homeTab == AppFooterTab.home ? _HomeMode.modules : _HomeMode.dashboard;
    if (_mode == target) return;
    setState(() {
      _mode = target;
      if (_mode == _HomeMode.dashboard) {
        _searchController.clear();
        _selectedGroupKey = null;
        _searchQuery = '';
      }
    });
  }

  @override
  void dispose() {
    _shellController?.removeListener(_syncFromShell);
    _shellController?.setDrawerOpen(false);
    _attendanceCubit?.close();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final error = await context.read<AuthSessionCubit>().refreshProfile();
    if (!mounted) return;
    setState(() => _refreshing = false);
    if (error != null && error.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }

  void _openModule(
    BuildContext context,
    AccessModuleGroup group,
    AccessModuleItem item,
    UserProfile profile,
  ) {
    switch (item.key) {
      case 'my-fees':
        context.push(AppRoutes.myFees);
        return;
      case 'my-payroll':
        context.push(AppRoutes.myPayroll);
        return;
      case 'expense-claims':
        context.push(AppRoutes.expenseClaims);
        return;
      case 'employee-attendance':
        context.push(AppRoutes.attendance);
        return;
      case 'attendance':
      case 'homework':
      case 'timetable':
      case 'syllabus':
      case 'lesson-planner':
      case 'exams':
      case 'teaching-materials':
        context.push('${AppRoutes.academics}?tab=${item.key}');
        return;
      case 'leave-apply':
        context.push(AppRoutes.leaveApply);
        return;
      case 'leave-history':
        context.push(AppRoutes.leaveHistory);
        return;
      case 'leave-requests':
        context.push(AppRoutes.leaveRequests);
        return;
      case 'leave-balances':
        context.push(AppRoutes.leaveBalances);
        return;
      case 'leave-types':
        context.push(AppRoutes.leaveTypes);
        return;
      case 'leave-calendar':
        context.push(AppRoutes.leaveCalendar);
        return;
      case 'leave-holidays':
        context.push(AppRoutes.leaveHolidays);
        return;
      case 'certificates':
        context.push(AppRoutes.certificates);
        return;
      case 'standards':
        context.push(AppRoutes.standards);
        return;
      case 'library':
        context.push(AppRoutes.library);
        return;
      case 'ptm':
        context.push(AppRoutes.ptm);
        return;
      // Students open their own record; staff still get the permissions sheet below.
      case 'student-insights' when profile.isStudent:
        context.push(AppRoutes.myInsights);
        return;
      case 'student-portfolio' when profile.isStudent:
        context.push(AppRoutes.myPortfolio);
        return;
      // Staff pick a student first.
      case 'student-insights':
        context.push(AppRoutes.studentInsightsPicker);
        return;
      case 'student-portfolio':
        context.push(AppRoutes.studentPortfolioPicker);
        return;
    }
    final granted = item.grantedPermissions(profile);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => ModulePermissionsSheet(
        group: group,
        item: item,
        grantedPermissions: granted,
      ),
    );
  }

  /// School users go straight to My Profile. Platform admins have no School profile, so they
  /// keep the access sheet (roles, refresh and sign out).
  void _openProfileSheet(UserProfile profile) {
    if (!profile.isPlatformAdmin) {
      context.push(AppRoutes.myProfile);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => AccessProfileSheet(
        profile: profile,
        refreshing: _refreshing,
        onRefresh: _refresh,
        onSignOut: () => context.read<AuthSessionCubit>().signOut(),
      ),
    );
  }

  ModuleEntry? _findByKey(List<AccessModuleGroup> groups, String key) {
    for (final group in groups) {
      for (final item in group.items) {
        if (item.key == key) return ModuleEntry(group: group, item: item);
      }
    }
    return null;
  }

  List<_WorkflowTask> _buildWorkflows(
    List<AccessModuleGroup> groups,
    UserProfile profile,
  ) {
    final items = <_WorkflowTask>[];

    void addIfPresent(
      String key, {
      required String title,
      required String subtitle,
      required String statusLabel,
      required _WorkflowFilter category,
      required Color pillBg,
      required Color pillFg,
      required Color iconBg,
      required Color iconFg,
    }) {
      final entry = _findByKey(groups, key);
      if (entry == null) return;
      items.add(
        _WorkflowTask(
          title: title,
          subtitle: subtitle,
          statusLabel: statusLabel,
          category: category,
          icon: entry.item.icon,
          pillBg: pillBg,
          pillFg: pillFg,
          iconBg: iconBg,
          iconFg: iconFg,
          onTap: () => _openModule(context, entry.group, entry.item, profile),
        ),
      );
    }

    addIfPresent(
      'leave-requests',
      title: 'Leave Requests',
      subtitle: 'Review & approve team applications',
      statusLabel: 'In Progress',
      category: _WorkflowFilter.pending,
      pillBg: const Color(0xFFFDEEE0),
      pillFg: const Color(0xFF9C5123),
      iconBg: const Color(0xFFEDE8FA),
      iconFg: const Color(0xFF523593),
    );
    addIfPresent(
      'employee-attendance',
      title: 'Staff Attendance',
      subtitle: 'Daily shift punch & check-in',
      statusLabel: 'Ongoing',
      category: _WorkflowFilter.ongoing,
      pillBg: const Color(0xFFDDF1E4),
      pillFg: const Color(0xFF1D6242),
      iconBg: const Color(0xFFE6F3EA),
      iconFg: const Color(0xFF1D6242),
    );
    addIfPresent(
      'admissions',
      title: 'Admissions Review',
      subtitle: 'Applications & enrollment stages',
      statusLabel: 'To Do',
      category: _WorkflowFilter.todo,
      pillBg: const Color(0xFFE8F1FD),
      pillFg: const Color(0xFF245494),
      iconBg: const Color(0xFFFCE9F0),
      iconFg: const Color(0xFF8D3256),
    );
    addIfPresent(
      'timetable',
      title: 'Class Timetable',
      subtitle: profile.isStudent ? 'Your daily class schedule' : 'Assigned teaching periods',
      statusLabel: 'Ongoing',
      category: _WorkflowFilter.ongoing,
      pillBg: const Color(0xFFDDF1E4),
      pillFg: const Color(0xFF1D6242),
      iconBg: const Color(0xFFE8F1FD),
      iconFg: const Color(0xFF245494),
    );
    addIfPresent(
      'homework',
      title: 'Homework',
      subtitle: profile.isStudent ? 'Assignments due & submissions' : 'Publish & grade class work',
      statusLabel: 'To Do',
      category: _WorkflowFilter.todo,
      pillBg: const Color(0xFFE8F1FD),
      pillFg: const Color(0xFF245494),
      iconBg: const Color(0xFFFDEEE0),
      iconFg: const Color(0xFF9C5123),
    );
    addIfPresent(
      'teaching-materials',
      title: 'Teaching Materials',
      subtitle: profile.isStudent ? 'Notes & files for your class' : 'Upload period study files',
      statusLabel: 'Ongoing',
      category: _WorkflowFilter.ongoing,
      pillBg: const Color(0xFFDDF1E4),
      pillFg: const Color(0xFF1D6242),
      iconBg: const Color(0xFFE6F3EA),
      iconFg: const Color(0xFF1D6242),
    );
    addIfPresent(
      'my-fees',
      title: 'My Fees & Payment',
      subtitle: 'Monthly installments & receipts',
      statusLabel: 'Pending',
      category: _WorkflowFilter.pending,
      pillBg: const Color(0xFFFDEEE0),
      pillFg: const Color(0xFF9C5123),
      iconBg: const Color(0xFFFCE9F0),
      iconFg: const Color(0xFF8D3256),
    );
    addIfPresent(
      'leave-apply',
      title: 'Apply Leave',
      subtitle: 'Submit time-off request',
      statusLabel: 'To Do',
      category: _WorkflowFilter.todo,
      pillBg: const Color(0xFFE8F1FD),
      pillFg: const Color(0xFF245494),
      iconBg: const Color(0xFFDDF1E4),
      iconFg: const Color(0xFF1D6242),
    );
    addIfPresent(
      'expense-claims',
      title: 'Expense Claims',
      subtitle: 'Submit & track your own reimbursements',
      statusLabel: 'Pending',
      category: _WorkflowFilter.pending,
      pillBg: const Color(0xFFFDEEE0),
      pillFg: const Color(0xFF9C5123),
      iconBg: const Color(0xFFFCE9F0),
      iconFg: const Color(0xFF8D3256),
    );
    addIfPresent(
      'leave-holidays',
      title: 'School Holidays',
      subtitle: 'Official academic holiday calendar',
      statusLabel: 'Ongoing',
      category: _WorkflowFilter.ongoing,
      pillBg: const Color(0xFFDDF1E4),
      pillFg: const Color(0xFF1D6242),
      iconBg: const Color(0xFFEDE8FA),
      iconFg: const Color(0xFF523593),
    );
    addIfPresent(
      'certificates',
      title: 'Certificates',
      subtitle: 'Drafts, issue & guardian requests',
      statusLabel: 'Pending',
      category: _WorkflowFilter.pending,
      pillBg: const Color(0xFFFDEEE0),
      pillFg: const Color(0xFF9C5123),
      iconBg: const Color(0xFFEDE8FA),
      iconFg: const Color(0xFF523593),
    );
    addIfPresent(
      'library',
      title: 'Library Desk',
      subtitle: 'Scan checkout, catalog & returns',
      statusLabel: 'Ongoing',
      category: _WorkflowFilter.ongoing,
      pillBg: const Color(0xFFDDF1E4),
      pillFg: const Color(0xFF1D6242),
      iconBg: const Color(0xFFE8F1FD),
      iconFg: const Color(0xFF245494),
    );
    addIfPresent(
      'ptm',
      title: 'Parent-Teacher Meetings',
      subtitle: profile.isStudent
          ? 'Request meetings & ask teachers questions'
          : 'Respond to requests & review students',
      statusLabel: 'Ongoing',
      category: _WorkflowFilter.ongoing,
      pillBg: const Color(0xFFDDF1E4),
      pillFg: const Color(0xFF1D6242),
      iconBg: const Color(0xFFEDE8FA),
      iconFg: const Color(0xFF523593),
    );

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final profile = context.select((AuthSessionCubit cubit) => cubit.state.profile);
    final savedSchoolCode = context.select((AuthSessionCubit cubit) => cubit.state.schoolCode);

    if (profile == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final displaySchoolCode =
        profile.schoolCode.isNotEmpty ? profile.schoolCode : savedSchoolCode;
    final groups = filterAccessModules(profile);
    final activeGroupKey =
        groups.any((g) => g.key == _selectedGroupKey) ? _selectedGroupKey : null;
    final activeGroup = activeGroupKey == null
        ? null
        : groups.firstWhere((g) => g.key == activeGroupKey);

    final allEntries = [
      for (final group in groups)
        for (final item in group.items) ModuleEntry(group: group, item: item),
    ];

    final term = _searchQuery.trim().toLowerCase();
    final filteredEntries = allEntries.where((entry) {
      if (activeGroupKey != null && entry.group.key != activeGroupKey) return false;
      if (term.isEmpty) return true;
      return entry.item.label.toLowerCase().contains(term) ||
          entry.item.description.toLowerCase().contains(term) ||
          entry.group.label.toLowerCase().contains(term);
    }).toList(growable: false);

    final workflows = _buildWorkflows(groups, profile);
    final leaveShortcut = _findByKey(groups, 'leave-history') ??
        _findByKey(groups, 'leave-apply') ??
        _findByKey(groups, 'leave-requests') ??
        _findByKey(groups, 'leave-holidays');

    final hasShell = _shellController != null;
    return BlocListener<AuthSessionCubit, AuthSessionState>(
      listenWhen: (prev, curr) =>
          prev.session != curr.session ||
          prev.profile?.isEmployee != curr.profile?.isEmployee,
      listener: (_, state) {
        if (!mounted) return;
        final previous = _attendanceCubit;
        _syncAttendanceCubit(state);
        if (previous != _attendanceCubit) {
          setState(() {});
        }
      },
      child: Scaffold(
      key: _scaffoldKey,
      extendBody: true,
      onDrawerChanged: (open) => _shellController?.setDrawerOpen(open),
      drawer: PortalDrawer(
        profile: profile,
        groups: groups,
        selectedGroupKey: activeGroupKey,
        onSelectGroup: (key) => setState(() {
          _selectedGroupKey = key;
          _mode = _HomeMode.modules;
          _shellController?.setHomeTab(AppFooterTab.home);
        }),
        onOpenItem: (group, item) => _openModule(context, group, item, profile),
        onSignOut: () => context.read<AuthSessionCubit>().signOut(),
      ),
      body: SafeArea(
        bottom: false,
        child: _mode == _HomeMode.dashboard
            ? _buildDashboardBody(
                context,
                theme,
                colors,
                profile,
                displaySchoolCode,
                allEntries,
                workflows,
              )
            : _buildModulesBody(
                context,
                theme,
                colors,
                profile,
                displaySchoolCode,
                activeGroupKey,
                activeGroup,
                allEntries,
                filteredEntries,
              ),
      ),
      bottomNavigationBar: hasShell
          ? null
          : AppFooter(
              activeTab:
                  _mode == _HomeMode.modules ? AppFooterTab.home : AppFooterTab.dashboard,
              hasLeave: leaveShortcut != null,
              hasMyFeesShortcut: profile.isStudent,
              onHomeTap: () {
                setState(() {
                  _mode = _HomeMode.modules;
                });
              },
              onDashboardTap: () {
                _searchController.clear();
                setState(() {
                  _mode = _HomeMode.dashboard;
                  _selectedGroupKey = null;
                  _searchQuery = '';
                });
              },
              onLeaveTap: leaveShortcut == null
                  ? null
                  : () => _openModule(
                        context,
                        leaveShortcut.group,
                        leaveShortcut.item,
                        profile,
                      ),
              onMyFeesTap:
                  profile.isStudent ? () => context.push(AppRoutes.myFees) : null,
              onProfileTap: () => _openProfileSheet(profile),
            ),
      ),
    );
  }

  Widget _buildDashboardBody(
    BuildContext context,
    ThemeData theme,
    ColorScheme colors,
    UserProfile profile,
    String schoolCode,
    List<ModuleEntry> allEntries,
    List<_WorkflowTask> workflows,
  ) {
    final isDark = theme.brightness == Brightness.dark;
    final displayName = profile.fullName.isEmpty ? profile.email : profile.fullName;
    final roleTitle = profile.roles.isNotEmpty
        ? profile.roles.first.name
        : (profile.designation.isNotEmpty ? profile.designation : 'Member');
    final locationName = profile.locations.isNotEmpty ? profile.locations.first.name : 'Main';

    final todoCount = workflows.where((w) => w.category == _WorkflowFilter.todo).length;
    final ongoingCount = workflows.where((w) => w.category == _WorkflowFilter.ongoing).length;
    final pendingCount = workflows.where((w) => w.category == _WorkflowFilter.pending).length;
    final visibleWorkflows = _workflowFilter == _WorkflowFilter.all
        ? workflows
        : workflows.where((w) => w.category == _workflowFilter).toList(growable: false);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          18,
          12,
          18,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                child: Text(
                  profile.initials,
                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$roleTitle · $locationName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      height: 3,
                      width: 68,
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ],
                ),
              ),
              if (schoolCode.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? colors.surfaceContainerHigh : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.6)),
                  ),
                  child: Text(
                    schoolCode,
                    style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Ready for Today\'s Tasks?',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Jump into your campus workflows and class schedules ($displayName)',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          if (profile.isEmployee) ...[
            EmployeePunchCard(
              key: ValueKey('dash-${profile.employeeId}'),
              cubit: _attendanceCubit,
            ),
            const SizedBox(height: 16),
          ],
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in [
                  (_WorkflowFilter.all, 'All'),
                  (_WorkflowFilter.todo, 'To Do'),
                  (_WorkflowFilter.ongoing, 'Ongoing'),
                  (_WorkflowFilter.pending, 'Pending'),
                ]) ...[
                  ChoiceChip(
                    label: Text(entry.$2),
                    selected: _workflowFilter == entry.$1,
                    showCheckmark: false,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    onSelected: (_) => setState(() => _workflowFilter = entry.$1),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _DashboardPastelCard(
                  background: colors.primaryContainer,
                  icon: Icons.check_circle_outline,
                  label: 'To Do Workflows',
                  value: '$todoCount Tasks',
                  onTap: () => setState(() => _workflowFilter = _WorkflowFilter.todo),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DashboardPastelCard(
                  background: colors.secondaryContainer,
                  icon: Icons.schedule_outlined,
                  label: 'Ongoing Schedules',
                  value: '$ongoingCount Active',
                  onTap: () => setState(() => _workflowFilter = _WorkflowFilter.ongoing),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _DashboardPastelCard(
                  background: colors.tertiaryContainer,
                  icon: Icons.apps_rounded,
                  label: 'All Modules',
                  value: '${allEntries.length}',
                  onTap: () => setState(() {
                    _mode = _HomeMode.modules;
                    _shellController?.setHomeTab(AppFooterTab.home);
                  }),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DashboardPastelCard(
                  background: Color.lerp(colors.primaryContainer, colors.secondaryContainer, 0.5)!,
                  icon: Icons.event_note_outlined,
                  label: 'Pending & Requests',
                  value: '$pendingCount Queued',
                  onTap: () => setState(() => _workflowFilter = _WorkflowFilter.pending),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? colors.surfaceContainerLow : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Active Workflows',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _mode = _HomeMode.modules;
                        _shellController?.setHomeTab(AppFooterTab.home);
                      }),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: const Text('All Modules'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (visibleWorkflows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      allEntries.isEmpty
                          ? 'No workflows assigned yet.'
                          : 'No workflows in this filter. Tap All or Home to browse modules.',
                      style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  for (final task in visibleWorkflows)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: task.onTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: task.iconBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(task.icon, size: 20, color: task.iconFg),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    task.title,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    task.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: task.pillBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                task.statusLabel,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: task.pillFg,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModulesBody(
    BuildContext context,
    ThemeData theme,
    ColorScheme colors,
    UserProfile profile,
    String schoolCode,
    String? activeGroupKey,
    AccessModuleGroup? activeGroup,
    List<ModuleEntry> allEntries,
    List<ModuleEntry> filteredEntries,
  ) {
    final hintExamples = allEntries.take(3).map((e) => e.item.label).join(', ');
    final searchHint = hintExamples.isEmpty
        ? 'Search modules'
        : 'Search ${allEntries.length} modules ($hintExamples...)';
    final sectionTitle =
        _searchQuery.trim().isNotEmpty ? 'Search Results' : (activeGroup?.label ?? 'All Modules');
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      children: [
        _ModulesTopBar(
          profile: profile,
          schoolCode: schoolCode,
          refreshing: _refreshing,
          onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
          onRefreshTap: _refresh,
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                10,
                16,
                20 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: searchHint,
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: isDark ? colors.surfaceContainerHigh : Colors.white,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (profile.isEmployee && _searchQuery.trim().isEmpty && activeGroup == null) ...[
                  EmployeePunchCard(
                    key: ValueKey(profile.employeeId),
                    cubit: _attendanceCubit,
                  ),
                  const SizedBox(height: 12),
                ],
                _CompactRoleCard(
                  profile: profile,
                  onTap: () => _openProfileSheet(profile),
                ),
                if ((profile.academicSession != null || profile.isStudent || profile.isTeacher) &&
                    _searchQuery.trim().isEmpty &&
                    activeGroup == null) ...[
                  const SizedBox(height: 10),
                  _AcademicSessionCard(
                    profile: profile,
                    onTap: () => context.push(AppRoutes.academics),
                  ),
                ],
                if (profile.isStudent && _searchQuery.trim().isEmpty && activeGroup == null) ...[
                  const SizedBox(height: 10),
                  _MyFeesQuickCard(
                    onTap: () => context.push(AppRoutes.myFees),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        sectionTitle,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (activeGroupKey != null) ...[
                      TextButton(
                        onPressed: () => setState(() => _selectedGroupKey = null),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text('Show all'),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      '${filteredEntries.length} modules',
                      style: theme.textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (allEntries.isEmpty)
                  _EmptyAccessCard(refreshing: _refreshing, onRefresh: _refresh)
                else if (filteredEntries.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Icon(Icons.search_off, size: 32, color: colors.onSurfaceVariant),
                          const SizedBox(height: 8),
                          Text(
                            'No modules match "$_searchQuery"',
                            style: theme.textTheme.titleSmall,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                                _selectedGroupKey = null;
                              });
                            },
                            child: const Text('Reset Filters'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filteredEntries.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.92,
                    ),
                    itemBuilder: (context, index) {
                      final entry = filteredEntries[index];
                      return ModuleGridCard(
                        entry: entry,
                        onTap: () => _openModule(context, entry.group, entry.item, profile),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _WorkflowTask {
  const _WorkflowTask({
    required this.title,
    required this.subtitle,
    required this.statusLabel,
    required this.category,
    required this.icon,
    required this.pillBg,
    required this.pillFg,
    required this.iconBg,
    required this.iconFg,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String statusLabel;
  final _WorkflowFilter category;
  final IconData icon;
  final Color pillBg;
  final Color pillFg;
  final Color iconBg;
  final Color iconFg;
  final VoidCallback onTap;
}

class _DashboardPastelCard extends StatelessWidget {
  const _DashboardPastelCard({
    required this.background,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final Color background;
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isDark ? Colors.black26 : Colors.white.withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 16),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModulesTopBar extends StatelessWidget {
  const _ModulesTopBar({
    required this.profile,
    required this.schoolCode,
    required this.refreshing,
    required this.onMenuTap,
    required this.onRefreshTap,
  });

  final UserProfile profile;
  final String schoolCode;
  final bool refreshing;
  final VoidCallback onMenuTap;
  final VoidCallback onRefreshTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final displayName = profile.fullName.isEmpty ? profile.email : profile.fullName;
    final mintBg = colors.primaryContainer;
    final mintFg = colors.onPrimaryContainer;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          Material(
            color: isDark ? colors.surfaceContainerHigh : Colors.white,
            shape: CircleBorder(
              side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onMenuTap,
              child: const Padding(
                padding: EdgeInsets.all(9),
                child: Icon(Icons.menu, size: 20),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (profile.schoolName.isNotEmpty)
                  Text(
                    profile.schoolName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          if (schoolCode.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: mintBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                schoolCode,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: mintFg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Material(
            color: isDark ? colors.surfaceContainerHigh : Colors.white,
            shape: CircleBorder(
              side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: refreshing ? null : onRefreshTap,
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: refreshing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh, size: 18),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactRoleCard extends StatelessWidget {
  const _CompactRoleCard({
    required this.profile,
    required this.onTap,
  });

  final UserProfile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final mintBg = colors.primaryContainer;
    final mintFg = colors.onPrimaryContainer;

    final primaryRole = profile.roles.isNotEmpty
        ? profile.roles.first.name
        : (profile.roleNames.isNotEmpty
              ? profile.roleNames.first
              : (profile.designation.isNotEmpty ? profile.designation : 'Account Access'));

    final locationSummary = profile.locations.isNotEmpty
        ? profile.locations.first.name
        : (profile.isCentralAdmin ? 'All Locations' : '');

    final metaParts = [
      if (profile.employeeId.isNotEmpty) profile.employeeId,
      if (profile.designation.isNotEmpty && profile.designation != primaryRole) profile.designation,
      if (locationSummary.isNotEmpty) locationSummary,
    ];

    return Material(
      color: isDark ? colors.surfaceContainerLow : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: mintBg,
                foregroundColor: mintFg,
                child: Text(
                  profile.initials,
                  style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      primaryRole,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (metaParts.isNotEmpty)
                      Text(
                        metaParts.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              if (profile.permissions.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: mintBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${profile.permissions.length} perms',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: mintFg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyAccessCard extends StatelessWidget {
  const _EmptyAccessCard({
    required this.refreshing,
    required this.onRefresh,
  });

  final bool refreshing;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(Icons.lock_outline, size: 36, color: colors.onSurfaceVariant),
            const SizedBox(height: 8),
            Text(
              'No module access assigned yet',
              style: theme.textTheme.titleSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'Ask your School Administrator to assign a Permission Group to your account.',
              style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: refreshing ? null : onRefresh,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Refresh Access'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AcademicSessionCard extends StatelessWidget {
  const _AcademicSessionCard({
    required this.profile,
    required this.onTap,
  });

  final UserProfile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final sessionLabel = profile.academicSession?.name.isNotEmpty == true
        ? 'Academic Session · ${profile.academicSession!.name}'
        : 'Academic Session';

    final subtitle = profile.isStudent
        ? [
            if (profile.studentProfile?.classLabel.isNotEmpty == true)
              profile.studentProfile!.classLabel,
            'My Timetable, Homework & Results',
          ].join(' · ')
        : profile.isTeacher
            ? '${profile.teacherProfile!.assignedClasses.length} classes · ${profile.teacherProfile!.assignedSubjects.length} subjects (My Scope)'
            : 'View academic schedule and session';

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [colors.primaryContainer, colors.secondaryContainer],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.45)),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black26 : Colors.white.withValues(alpha: 0.85),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.auto_stories_outlined, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sessionLabel,
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black26 : Colors.white.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Active Term',
                        style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const Spacer(),
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: isDark ? Colors.white : const Color(0xFF181A1F),
                      foregroundColor: isDark ? Colors.black : Colors.white,
                      child: const Icon(Icons.arrow_forward, size: 17),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MyFeesQuickCard extends StatelessWidget {
  const _MyFeesQuickCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Material(
      color: colors.secondaryContainer.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.primary.withValues(alpha: 0.25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                child: const Icon(Icons.account_balance_wallet_outlined, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My Fees & Online Payment',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                    Text(
                      'Pay monthly fee installments via Razorpay & view receipts',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
