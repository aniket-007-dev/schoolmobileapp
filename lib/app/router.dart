import 'dart:async';
import 'package:school_erp_app/features/academics/pages/academics_page.dart';
import 'package:school_erp_app/features/employee_attendance/pages/attendance_page.dart';
import 'package:school_erp_app/features/expenses/pages/expense_claims_page.dart';
import 'package:school_erp_app/features/fees/pages/my_fees_page.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:school_erp_app/app/routes.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/auth_session_state.dart';
import 'package:school_erp_app/core/widgets/app_footer.dart';
import 'package:school_erp_app/features/auth/pages/login_page.dart';
import 'package:school_erp_app/features/auth/pages/school_onboarding_page.dart';
import 'package:school_erp_app/features/certificates/pages/certificates_page.dart';
import 'package:school_erp_app/features/home/pages/home_page.dart';
import 'package:school_erp_app/features/leaves/pages/apply_leave_page.dart';
import 'package:school_erp_app/features/leaves/pages/leave_balance_page.dart';
import 'package:school_erp_app/features/leaves/pages/leave_calendar_page.dart';
import 'package:school_erp_app/features/leaves/pages/leave_history_page.dart';
import 'package:school_erp_app/features/leaves/pages/leave_holidays_page.dart';
import 'package:school_erp_app/features/leaves/pages/leave_types_page.dart';
import 'package:school_erp_app/features/library/pages/library_page.dart';
import 'package:school_erp_app/features/payroll/pages/my_payroll_page.dart';
import 'package:school_erp_app/features/profile/pages/my_profile_page.dart';
import 'package:school_erp_app/features/ptm/pages/ptm_page.dart';
import 'package:school_erp_app/features/standards/pages/standards_page.dart';
import 'package:school_erp_app/features/student_progress/pages/my_insights_page.dart';
import 'package:school_erp_app/features/student_progress/pages/my_portfolio_page.dart';
import 'package:school_erp_app/features/student_progress/pages/student_picker_page.dart';

/// Route graph with the sign-in guard. The guard reads [AuthSessionCubit.state] and runs again
/// whenever the cubit emits (refreshListenable), so sign in, sign out and an expired session all
/// move the user to the right screen from this one place.
GoRouter buildRouter(AuthSessionCubit auth) {
  final shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'app-footer-shell');
  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: _StreamListenable(auth.stream),
    redirect: (context, state) => authRedirect(
          auth.state.status,
          state.matchedLocation,
          hasSchoolCode: auth.state.hasSchoolCode,
        ),
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const _SplashPage()),
      GoRoute(path: AppRoutes.onboarding, builder: (_, _) => const SchoolOnboardingPage()),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginPage()),
      ShellRoute(
        navigatorKey: shellNavigatorKey,
        builder: (_, state, child) => AppFooterShell(
          location: state.matchedLocation,
          navigatorKey: shellNavigatorKey,
          child: child,
        ),
        routes: [
          GoRoute(
            path: AppRoutes.attendance,
            redirect: (_, _) => auth.state.profile?.isEmployee == true ? null : AppRoutes.home,
            builder: (_, _) => const AttendancePage(),
          ),
          GoRoute(
            path: AppRoutes.home,
            builder: (_, state) => HomePage(
              initialModulesMode: state.uri.queryParameters['tab'] == 'modules',
            ),
          ),
          GoRoute(
            path: AppRoutes.academics,
            builder: (_, state) => AcademicsPage(
              initialTab: AcademicsPage.parseTab(state.uri.queryParameters['tab']),
            ),
          ),
          GoRoute(path: AppRoutes.myFees, builder: (_, _) => const MyFeesPage()),
          GoRoute(
            path: AppRoutes.myPayroll,
            redirect: (_, _) {
              final profile = auth.state.profile;
              if (profile == null || !profile.isStaff || profile.isCentralAdmin) {
                return AppRoutes.home;
              }
              return profile.hasPermission('payroll:self') ? null : AppRoutes.home;
            },
            builder: (_, _) => const MyPayrollPage(),
          ),
          GoRoute(
            path: AppRoutes.expenseClaims,
            redirect: (_, _) {
              final profile = auth.state.profile;
              if (profile == null || !profile.isStaff) return AppRoutes.home;
              final allowed = profile.hasAnyPermission(const [
                'expenses:self',
                'expenses:read',
                'expenses:approve',
                'expenses:pay',
              ]);
              return allowed ? null : AppRoutes.home;
            },
            builder: (_, _) => const ExpenseClaimsPage(),
          ),
          GoRoute(path: AppRoutes.leaveApply, builder: (_, _) => const ApplyLeavePage()),
          GoRoute(path: AppRoutes.leaveHistory, builder: (_, _) => const LeaveHistoryPage()),
          GoRoute(
            path: AppRoutes.leaveRequests,
            builder: (_, _) => const LeaveHistoryPage(team: true),
          ),
          GoRoute(
            path: AppRoutes.leaveBalances,
            redirect: (_, _) => auth.state.profile?.isStudent == true ? AppRoutes.home : null,
            builder: (_, _) => const LeaveBalancePage(),
          ),
          GoRoute(
            path: AppRoutes.leaveTypes,
            redirect: (_, _) => auth.state.profile?.isStudent == true ? AppRoutes.home : null,
            builder: (_, _) => const LeaveTypesPage(),
          ),
          GoRoute(
            path: AppRoutes.leaveCalendar,
            redirect: (_, _) => auth.state.profile?.isStudent == true ? AppRoutes.home : null,
            builder: (_, _) => const LeaveCalendarPage(),
          ),
          GoRoute(
            path: AppRoutes.leaveHolidays,
            builder: (_, _) => const LeaveHolidaysPage(),
          ),
          GoRoute(
            path: AppRoutes.certificates,
            redirect: (_, _) =>
                auth.state.profile?.hasPermission('certificates:read') == true
                    ? null
                    : AppRoutes.home,
            builder: (_, _) => const CertificatesPage(),
          ),
          GoRoute(
            path: AppRoutes.standards,
            redirect: (_, _) {
              final profile = auth.state.profile;
              if (profile == null || !profile.isStaff) return AppRoutes.home;
              if (profile.isTeacher && !profile.isCentralAdmin) return AppRoutes.home;
              return profile.hasPermission('standards:read') ? null : AppRoutes.home;
            },
            builder: (_, _) => const StandardsPage(),
          ),
          GoRoute(
            path: AppRoutes.library,
            redirect: (_, _) {
              final profile = auth.state.profile;
              if (profile == null || !profile.isStaff) return AppRoutes.home;
              return profile.hasPermission('library:read') ? null : AppRoutes.home;
            },
            builder: (_, _) => const LibraryPage(),
          ),
          GoRoute(
            path: AppRoutes.ptm,
            redirect: (_, _) {
              final profile = auth.state.profile;
              if (profile == null || profile.isPlatformAdmin) return AppRoutes.home;
              return profile.hasPermission('ptm:read') ? null : AppRoutes.home;
            },
            builder: (_, _) => const PtmPage(),
          ),
          // Students only: both screens show the signed-in student's own record.
          GoRoute(
            path: AppRoutes.myInsights,
            redirect: (_, _) => auth.state.profile?.isStudent == true ? null : AppRoutes.home,
            builder: (_, _) => const MyInsightsPage(),
          ),
          GoRoute(
            path: AppRoutes.myPortfolio,
            redirect: (_, _) => auth.state.profile?.isStudent == true ? null : AppRoutes.home,
            builder: (_, _) => const MyPortfolioPage(),
          ),
          // Staff screens for any student they may see. The backend also checks location.
          GoRoute(
            path: AppRoutes.studentInsightsPicker,
            redirect: (_, _) => _canReadStudents(auth, 'student_insights:read') ? null : AppRoutes.home,
            builder: (_, _) => const StudentPickerPage(view: StudentProgressView.insights),
            routes: [
              GoRoute(
                path: ':studentId',
                builder: (_, state) => MyInsightsPage(studentId: state.pathParameters['studentId']),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.studentPortfolioPicker,
            redirect: (_, _) => _canReadStudents(auth, 'student_portfolio:read') ? null : AppRoutes.home,
            builder: (_, _) => const StudentPickerPage(view: StudentProgressView.portfolio),
            routes: [
              GoRoute(
                path: ':studentId',
                builder: (_, state) => MyPortfolioPage(studentId: state.pathParameters['studentId']),
              ),
            ],
          ),
          // Every School user has a profile; platform admins do not.
          GoRoute(
            path: AppRoutes.myProfile,
            redirect: (_, _) => auth.state.profile?.isPlatformAdmin == true ? AppRoutes.home : null,
            builder: (_, _) => const MyProfilePage(),
          ),
        ],
      ),
    ],
  );
}

/// Staff with the module permission (or the general student read permission) only.
bool _canReadStudents(AuthSessionCubit auth, String permission) {
  final profile = auth.state.profile;
  return profile != null &&
      profile.isStaff &&
      profile.hasAnyPermission([permission, 'students:read']);
}

/// Pure, so it can be unit tested without building any screen.
String? authRedirect(
  AuthStatus status,
  String location, {
  bool hasSchoolCode = true,
}) {
  final onLoginPage = location == AppRoutes.login;
  final onOnboardingPage = location == AppRoutes.onboarding;
  switch (status) {
    case AuthStatus.unknown:
      return location == AppRoutes.splash ? null : AppRoutes.splash;
    case AuthStatus.unauthenticated:
      if (!hasSchoolCode) {
        return onOnboardingPage ? null : AppRoutes.onboarding;
      }
      return onLoginPage ? null : AppRoutes.login;
    case AuthStatus.authenticated:
      return onLoginPage || onOnboardingPage || location == AppRoutes.splash
          ? AppRoutes.home
          : null;
  }
}

class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<Object?> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

/// Shown for the moment it takes to read the saved session.
class _SplashPage extends StatelessWidget {
  const _SplashPage();

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}
