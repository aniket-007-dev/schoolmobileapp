import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/core/widgets/app_footer.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/auth/repository/auth_repository.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  const session = Session(accessToken: 'token', refreshToken: 'refresh');
  const teacher = UserProfile(
    userId: 'teacher-1',
    firstName: 'Demo',
    lastName: 'Teacher',
    email: 'teacher@educript.local',
    userType: 'STAFF',
    schoolName: 'Test School',
    schoolCode: 'SCH0021',
    employeeId: 'TCH-01',
    permissions: ['leaves:self', 'timetable:read'],
  );

  testWidgets('AppFooter renders transparent glass pill and stays visible across shell routes',
      (tester) async {
    final authCubit = AuthSessionCubit(_MockAuthRepository())..signedIn(session, teacher);
    addTearDown(authCubit.close);

    final shellNavKey = GlobalKey<NavigatorState>();
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        ShellRoute(
          navigatorKey: shellNavKey,
          builder: (_, state, child) => AppFooterShell(
            location: state.matchedLocation,
            navigatorKey: shellNavKey,
            child: child,
          ),
          routes: [
            GoRoute(
              path: '/home',
              builder: (_, _) => const Scaffold(body: Center(child: Text('Home Body'))),
            ),
            GoRoute(
              path: '/academics',
              builder: (_, _) => const Scaffold(
                body: Center(child: Text('Academics Body')),
              ),
            ),
            GoRoute(
              path: '/my-profile',
              builder: (_, _) => const Scaffold(body: Center(child: Text('My Profile Screen'))),
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      BlocProvider.value(
        value: authCubit,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppFooter), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.byKey(const ValueKey('taskbar-back-handle')), findsNothing);

    final glassContainer = tester.widget<Container>(
      find.descendant(of: find.byType(BackdropFilter), matching: find.byType(Container)).first,
    );
    final decoration = glassContainer.decoration! as BoxDecoration;
    expect(decoration.color!.a, lessThan(0.5));

    unawaited(router.push('/academics'));
    await tester.pumpAndSettle();

    expect(find.text('Academics Body'), findsOneWidget);
    expect(find.byType(AppFooter), findsOneWidget);
    expect(find.byKey(const ValueKey('taskbar-back-handle')), findsNothing);
    // Secondary module screens must not falsely highlight Home or Dashboard.
    expect(find.descendant(of: find.byType(AppFooter), matching: find.text('Home')), findsNothing);
    expect(find.descendant(of: find.byType(AppFooter), matching: find.text('Dashboard')), findsNothing);
    expect(find.descendant(of: find.byType(AppFooter), matching: find.text('Leave')), findsNothing);
    expect(find.descendant(of: find.byType(AppFooter), matching: find.text('Profile')), findsNothing);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Home Body'), findsOneWidget);

    // Tapping the Profile icon in the footer opens My Profile and highlights Profile instead of Home.
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    expect(find.text('My Profile Screen'), findsOneWidget);
    expect(find.descendant(of: find.byType(AppFooter), matching: find.text('Profile')), findsOneWidget);
    expect(find.descendant(of: find.byType(AppFooter), matching: find.text('Home')), findsNothing);
    expect(find.descendant(of: find.byType(AppFooter), matching: find.text('Dashboard')), findsNothing);

    // Popping back restores the Dashboard active state in the footer.
    router.pop();
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(AppFooter), matching: find.text('Dashboard')), findsOneWidget);
    expect(find.descendant(of: find.byType(AppFooter), matching: find.text('Profile')), findsNothing);
  });
}
