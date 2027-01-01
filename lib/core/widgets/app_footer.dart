import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:school_erp_app/app/routes.dart';
import 'package:school_erp_app/core/config/access_modules.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/home/widgets/access_profile_sheet.dart';

/// Shared tabs shown inside the transparent floating footer.
enum AppFooterTab { home, dashboard, myFees, leave, profile }

/// Coordinates active Home/Dashboard sub-mode and drawer visibility
/// between [AppFooterShell] and screens rendered inside its `ShellRoute`.
class AppFooterShellController extends ChangeNotifier {
  AppFooterTab _homeTab = AppFooterTab.dashboard;
  bool _drawerOpen = false;

  AppFooterTab get homeTab => _homeTab;
  bool get drawerOpen => _drawerOpen;

  void setHomeTab(AppFooterTab tab) {
    if (tab != AppFooterTab.home && tab != AppFooterTab.dashboard) return;
    if (_homeTab == tab) return;
    _homeTab = tab;
    notifyListeners();
  }

  void setDrawerOpen(bool open) {
    if (_drawerOpen == open) return;
    _drawerOpen = open;
    notifyListeners();
  }
}

/// Marks descendants rendered inside [AppFooterShell] so individual pages do not render
/// duplicate footers.
class AppFooterShellScope extends InheritedNotifier<AppFooterShellController> {
  const AppFooterShellScope({
    super.key,
    required AppFooterShellController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppFooterShellController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppFooterShellScope>()?.notifier;
  }

  static bool hasShell(BuildContext context) => maybeOf(context) != null;
}

/// Persistent shell wrapping every authenticated route with a floating, transparent footer.
class AppFooterShell extends StatefulWidget {
  const AppFooterShell({
    super.key,
    required this.location,
    required this.navigatorKey,
    required this.child,
  });

  final String location;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<AppFooterShell> createState() => _AppFooterShellState();
}

class _AppFooterShellState extends State<AppFooterShell> {
  final AppFooterShellController _controller = AppFooterShellController();
  bool _refreshing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _refreshProfile() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final error = await context.read<AuthSessionCubit>().refreshProfile();
    if (!mounted) return;
    setState(() => _refreshing = false);
    if (error != null && error.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  String? _leaveRouteFor(UserProfile profile) {
    final groups = filterAccessModules(profile);
    for (final key in ['leave-history', 'leave-apply', 'leave-requests', 'leave-holidays']) {
      final exists = groups.any((g) => g.items.any((i) => i.key == key));
      if (exists) {
        return switch (key) {
          'leave-history' => AppRoutes.leaveHistory,
          'leave-apply' => AppRoutes.leaveApply,
          'leave-requests' => AppRoutes.leaveRequests,
          _ => AppRoutes.leaveHolidays,
        };
      }
    }
    return null;
  }

  String _currentLocation(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final config = router.routerDelegate.currentConfiguration;
      if (config.isNotEmpty) {
        final matched = config.last.matchedLocation;
        if (matched.isNotEmpty) return matched;
      }
      final uriPath = config.uri.path;
      if (uriPath.isNotEmpty) return uriPath;
    }
    return widget.location;
  }

  AppFooterTab? _resolveActiveTab(String location, AppFooterTab homeTab) {
    if (location == AppRoutes.home) return homeTab;
    if (location == AppRoutes.myFees) return AppFooterTab.myFees;
    if (location.startsWith('/leaves/')) return AppFooterTab.leave;
    if (location == AppRoutes.myProfile) return AppFooterTab.profile;
    return null;
  }

  void _openProfileSheet(UserProfile profile, String currentLocation) {
    if (!profile.isPlatformAdmin) {
      if (currentLocation != AppRoutes.myProfile) {
        context.push(AppRoutes.myProfile);
      }
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => AccessProfileSheet(
        profile: profile,
        refreshing: _refreshing,
        onRefresh: _refreshProfile,
        onSignOut: () => context.read<AuthSessionCubit>().signOut(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.select((AuthSessionCubit cubit) => cubit.state.profile);
    final routerDelegate = GoRouter.maybeOf(context)?.routerDelegate;
    final listenable = routerDelegate == null
        ? _controller
        : Listenable.merge([_controller, routerDelegate]);
    final mediaQuery = MediaQuery.of(context);
    final keyboardOpen = mediaQuery.viewInsets.bottom > 0;

    return AppFooterShellScope(
      controller: _controller,
      child: ListenableBuilder(
        listenable: listenable,
        builder: (context, _) {
          final currentLocation = _currentLocation(context);
          final showFooter = profile != null && !keyboardOpen && !_controller.drawerOpen;
          final leaveRoute = profile == null ? null : _leaveRouteFor(profile);
          final activeTab = _resolveActiveTab(currentLocation, _controller.homeTab);
          final childMediaQuery = showFooter
              ? mediaQuery.copyWith(
                  padding: mediaQuery.padding.copyWith(
                    bottom: mediaQuery.padding.bottom + AppFooter.reservedHeight,
                  ),
                )
              : mediaQuery;

          return Stack(
            fit: StackFit.expand,
            children: [
              MediaQuery(
                data: childMediaQuery,
                child: widget.child,
              ),
              if (showFooter)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Material(
                    type: MaterialType.transparency,
                    child: AppFooter(
                      activeTab: activeTab,
                      hasLeave: leaveRoute != null,
                      hasMyFeesShortcut: profile.isStudent,
                      onHomeTap: () {
                        _controller.setHomeTab(AppFooterTab.home);
                        if (currentLocation != AppRoutes.home) {
                          context.go('${AppRoutes.home}?tab=modules');
                        }
                      },
                      onDashboardTap: () {
                        _controller.setHomeTab(AppFooterTab.dashboard);
                        if (currentLocation != AppRoutes.home) {
                          context.go('${AppRoutes.home}?tab=dashboard');
                        }
                      },
                      onLeaveTap: leaveRoute == null
                          ? null
                          : () {
                              if (currentLocation != leaveRoute) {
                                context.push(leaveRoute);
                              }
                            },
                      onMyFeesTap: profile.isStudent
                          ? () {
                              if (currentLocation != AppRoutes.myFees) {
                                context.push(AppRoutes.myFees);
                              }
                            }
                          : null,
                      onProfileTap: () => _openProfileSheet(profile, currentLocation),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Transparent frosted-glass floating footer shown across all authenticated screens.
class AppFooter extends StatelessWidget {
  const AppFooter({
    super.key,
    required this.activeTab,
    required this.hasLeave,
    this.hasMyFeesShortcut = false,
    required this.onHomeTap,
    required this.onDashboardTap,
    required this.onLeaveTap,
    this.onMyFeesTap,
    required this.onProfileTap,
  });

  /// Vertical space reserved above the bottom safe-area inset so scrollable content
  /// and screen-level action bars remain reachable above the floating footer.
  static const double reservedHeight = 72.0;

  final AppFooterTab? activeTab;
  final bool hasLeave;
  final bool hasMyFeesShortcut;
  final VoidCallback onHomeTap;
  final VoidCallback onDashboardTap;
  final VoidCallback? onLeaveTap;
  final VoidCallback? onMyFeesTap;
  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final customSchoolTheme = context.select(
      (AuthSessionCubit c) => !(c.state.activeSchoolTheme?.isDefault ?? true),
    );
    final activeBg = customSchoolTheme
        ? colors.primary
        : (isDark ? Colors.white : const Color(0xFF181A1F));
    final activeFg = customSchoolTheme
        ? colors.onPrimary
        : (isDark ? Colors.black : Colors.white);

    final glassFill = isDark
        ? colors.surfaceContainerLow.withValues(alpha: 0.42)
        : Colors.white.withValues(alpha: 0.36);
    final glassBorder = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : colors.outlineVariant.withValues(alpha: 0.45);

    final items = <_FooterItem>[
      _FooterItem(
        icon: activeTab == AppFooterTab.home ? Icons.home : Icons.home_outlined,
        label: 'Home',
        active: activeTab == AppFooterTab.home,
        onTap: onHomeTap,
      ),
      _FooterItem(
        icon: activeTab == AppFooterTab.dashboard ? Icons.dashboard : Icons.dashboard_outlined,
        label: 'Dashboard',
        active: activeTab == AppFooterTab.dashboard,
        onTap: onDashboardTap,
      ),
      if (hasMyFeesShortcut && onMyFeesTap != null)
        _FooterItem(
          icon: activeTab == AppFooterTab.myFees
              ? Icons.account_balance_wallet
              : Icons.account_balance_wallet_outlined,
          label: 'My Fees',
          active: activeTab == AppFooterTab.myFees,
          onTap: onMyFeesTap!,
        )
      else if (hasLeave && onLeaveTap != null)
        _FooterItem(
          icon: activeTab == AppFooterTab.leave
              ? Icons.calendar_month
              : Icons.calendar_month_outlined,
          label: 'Leave',
          active: activeTab == AppFooterTab.leave,
          onTap: onLeaveTap!,
        ),
      _FooterItem(
        icon: activeTab == AppFooterTab.profile ? Icons.person : Icons.person_outline,
        label: 'Profile',
        active: activeTab == AppFooterTab.profile,
        onTap: onProfileTap,
      ),
    ];

    return ColoredBox(
      color: Colors.transparent,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  height: 58,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: glassFill,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: glassBorder),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final item in items)
                        InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: item.onTap,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: EdgeInsets.symmetric(
                              horizontal: item.active ? 16 : 14,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: item.active ? activeBg : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  item.icon,
                                  size: 20,
                                  color: item.active ? activeFg : colors.onSurfaceVariant,
                                ),
                                if (item.active) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    item.label,
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color: activeFg,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FooterItem {
  const _FooterItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
}
