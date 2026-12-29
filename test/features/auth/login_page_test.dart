import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:school_erp_app/core/network/api_client.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/auth_session_state.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/core/storage/session_store.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/auth/pages/login_page.dart';
import 'package:school_erp_app/features/auth/pages/school_onboarding_page.dart';
import 'package:school_erp_app/features/auth/repository/auth_repository.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockApiClient extends Mock implements ApiClient {}

void main() {
  testWidgets('first-time onboarding saves School ID and persists across subsequent restore', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = MemorySessionStore();
    final realRepo = AuthRepository(_MockApiClient(), store);
    final cubit = AuthSessionCubit(realRepo);
    await cubit.restore();

    expect(cubit.state.status, AuthStatus.unauthenticated);
    expect(cubit.state.hasSchoolCode, isFalse);

    await tester.pumpWidget(
      MaterialApp(
        home: RepositoryProvider<AuthRepository>.value(
          value: realRepo,
          child: BlocProvider<AuthSessionCubit>.value(
            value: cubit,
            child: const SchoolOnboardingPage(),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), 'sch0021');
    await tester.tap(find.text('Start Portal'));
    await tester.pumpAndSettle();

    expect(await store.readSchoolCode(), 'SCH0021');
    expect(cubit.state.schoolCode, 'SCH0021');
    expect(cubit.state.hasSchoolCode, isTrue);

    // Simulating reopening the app later: schoolCode restores directly for LoginPage.
    final nextCubit = AuthSessionCubit(realRepo);
    await nextCubit.restore();
    expect(nextCubit.state.status, AuthStatus.unauthenticated);
    expect(nextCubit.state.hasSchoolCode, isTrue);
    expect(nextCubit.state.schoolCode, 'SCH0021');

    await cubit.close();
    await nextCubit.close();
  });

  testWidgets('login page pre-fills saved School Code and submits with Slide to Sign in', (
    tester,
  ) async {
    final repo = _MockAuthRepository();
    when(() => repo.readSavedSchoolCode()).thenAnswer((_) async => 'SCH0021');
    when(() => repo.restoreSession()).thenAnswer((_) async => null);

    final sessionCubit = AuthSessionCubit(repo);
    await sessionCubit.restore();

    const session = Session(accessToken: 'access', refreshToken: 'refresh');
    const profile = UserProfile(
      firstName: 'Riya',
      lastName: 'Sen',
      email: 'teacher.sch0021@educript.local',
      userType: 'STAFF',
      schoolName: 'Subhasgram Vidyalaya',
      schoolCode: 'SCH0021',
    );

    when(
      () => repo.login(
        email: 'teacher.sch0021@educript.local',
        password: 'Teacher@1234',
        schoolCode: 'SCH0021',
      ),
    ).thenAnswer((_) async => (session: session, profile: profile));

    await tester.pumpWidget(
      MaterialApp(
        home: RepositoryProvider<AuthRepository>.value(
          value: repo,
          child: BlocProvider<AuthSessionCubit>.value(
            value: sessionCubit,
            child: const LoginPage(),
          ),
        ),
      ),
    );

    expect(find.text('School Code'), findsOneWidget);
    expect(find.text('SCH0021'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'teacher.sch0021@educript.local',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Enter your password'),
      'Teacher@1234',
    );
    await tester.tap(find.text('Slide to Sign in'));
    await tester.pumpAndSettle();

    verify(
      () => repo.login(
        email: 'teacher.sch0021@educript.local',
        password: 'Teacher@1234',
        schoolCode: 'SCH0021',
      ),
    ).called(1);

    await sessionCubit.close();
  });

  testWidgets('allows signing in without entering School Code when none is saved', (tester) async {
    final repo = _MockAuthRepository();
    final sessionCubit = AuthSessionCubit(repo);
    const session = Session(accessToken: 'access', refreshToken: 'refresh');
    const profile = UserProfile(
      firstName: 'Riya',
      lastName: 'Sen',
      email: 'teacher.sch0021@educript.local',
      userType: 'STAFF',
      schoolName: 'Subhasgram Vidyalaya',
    );

    when(
      () => repo.login(
        email: 'teacher.sch0021@educript.local',
        password: 'Teacher@1234',
        schoolCode: '',
      ),
    ).thenAnswer((_) async => (session: session, profile: profile));

    await tester.pumpWidget(
      MaterialApp(
        home: RepositoryProvider<AuthRepository>.value(
          value: repo,
          child: BlocProvider<AuthSessionCubit>.value(
            value: sessionCubit,
            child: const LoginPage(),
          ),
        ),
      ),
    );

    expect(find.text('School Code (Optional)'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'teacher.sch0021@educript.local',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Enter your password'),
      'Teacher@1234',
    );
    await tester.tap(find.text('Slide to Sign in'));
    await tester.pumpAndSettle();

    verify(
      () => repo.login(
        email: 'teacher.sch0021@educript.local',
        password: 'Teacher@1234',
        schoolCode: '',
      ),
    ).called(1);

    await sessionCubit.close();
  });
}
