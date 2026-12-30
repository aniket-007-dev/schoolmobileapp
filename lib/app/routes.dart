/// Every route path in one place. Add new screens here first.
abstract final class AppRoutes {
  static const splash = '/';
  static const onboarding = '/onboarding';
  static const login = '/login';

  /// Landing page after sign in.
  static const home = '/home';

  static const academics = '/academics';
  static const myFees = '/my-fees';
  static const attendance = '/employee-attendance';
  static const leaveApply = '/leaves/apply';
  static const leaveHistory = '/leaves/history';
  static const leaveRequests = '/leaves/requests';
  static const leaveBalances = '/leaves/balances';
  static const leaveTypes = '/leaves/types';
  static const leaveCalendar = '/leaves/calendar';
  static const leaveHolidays = '/leaves/holidays';
  static const certificates = '/academics/certificates';
  static const standards = '/academics/standards';
  static const library = '/academics/library';

  /// The logged-in student's own Insights and Portfolio.
  static const myInsights = '/my-insights';
  static const myPortfolio = '/my-portfolio';

  /// The signed-in user's own profile (view and edit contact details).
  static const myProfile = '/my-profile';
}
