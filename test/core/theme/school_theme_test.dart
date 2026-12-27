import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:school_erp_app/app/app.dart';
import 'package:school_erp_app/core/network/api_client.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/core/storage/session_store.dart';
import 'package:school_erp_app/core/theme/app_theme.dart';
import 'package:school_erp_app/core/theme/school_theme.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/auth/repository/auth_repository.dart';

class _MockApiClient extends Mock implements ApiClient {}

void main() {
  test('UserProfile.fromJson parses school.theme for both Employee and Student accounts', () {
    final teacher = UserProfile.fromJson(const {
      'user': {'id': 'u-t1', 'firstName': 'Riya', 'lastName': 'Sen', 'email': 't@s.in', 'userType': 'STAFF'},
      'school': {
        'name': 'Subhasgram Vidyalaya',
        'code': 'SCH0021',
        'theme': {
          'primaryColor': '#be123c',
          'secondaryColor': '#d97706',
          'surfaceColor': '#881337',
        },
      },
      'permissions': ['students:read'],
    });

    final student = UserProfile.fromJson(const {
      'user': {'id': 'u-s1', 'firstName': 'Aarav', 'lastName': 'Das', 'email': 's@s.in', 'userType': 'STUDENT'},
      'school': {
        'name': 'Subhasgram Vidyalaya',
        'code': 'SCH0021',
        'theme': {
          'primaryColor': '#be123c',
          'secondaryColor': '#d97706',
          'surfaceColor': '#881337',
        },
      },
      'permissions': ['homework:read'],
    });

    expect(teacher.schoolTheme?.primaryHex, '#be123c');
    expect(teacher.schoolTheme?.secondaryHex, '#d97706');
    expect(teacher.schoolTheme?.surfaceHex, '#881337');
    expect(student.schoolTheme, teacher.schoolTheme);
  });

  test('AppTheme builds distinct palettes per school theme', () {
    const crimson = SchoolThemeColors(
      primaryHex: '#be123c',
      secondaryHex: '#d97706',
      surfaceHex: '#881337',
    );
    const indigo = SchoolThemeColors(
      primaryHex: '#4f46e5',
      secondaryHex: '#0ea5e9',
      surfaceHex: '#312e81',
    );

    final crimsonTheme = AppTheme.lightFor(crimson);
    final indigoTheme = AppTheme.lightFor(indigo);

    expect(crimsonTheme.colorScheme.primary, isNot(indigoTheme.colorScheme.primary));
    expect(crimsonTheme.colorScheme.secondary, isNot(indigoTheme.colorScheme.secondary));
    expect(
      crimsonTheme.colorScheme.primaryContainer,
      isNot(indigoTheme.colorScheme.primaryContainer),
    );
  });

  test('AuthSessionCubit persists and refreshes schoolTheme for employees and resets on school switch', () async {
    final api = _MockApiClient();
    final store = MemorySessionStore(initialSchoolCode: 'SCH0021');
    const session = Session(accessToken: 'tok', refreshToken: 'ref');
    await store.write(session);

    when(() => api.get('auth/me', session: session)).thenAnswer(
      (_) async => {
        'user': {'id': 'u-s1', 'firstName': 'Aarav', 'lastName': 'Das', 'email': 's@s.in', 'userType': 'STUDENT'},
        'school': {
          'name': 'Subhasgram Vidyalaya',
          'code': 'SCH0021',
          'theme': {
            'primaryColor': '#4f46e5',
            'secondaryColor': '#0ea5e9',
            'surfaceColor': '#312e81',
          },
        },
        'permissions': ['homework:read'],
      },
    );

    final repo = AuthRepository(api, store);
    final cubit = AuthSessionCubit(repo);
    await cubit.restore();

    expect(cubit.state.activeSchoolTheme?.primaryHex, '#4f46e5');
    expect((await store.readSchoolTheme())?.primaryHex, '#4f46e5');

    // Signing out preserves school colors for the same school's login screen.
    when(() => api.post('auth/logout', session: session)).thenAnswer((_) async => null);
    await cubit.signOut();
    expect(cubit.state.activeSchoolTheme?.primaryHex, '#4f46e5');

    // Switching school clears cached school colors too.
    await cubit.resetSchoolCode();
    expect(cubit.state.activeSchoolTheme, isNull);
    expect(await store.readSchoolTheme(), isNull);

    await cubit.close();
  });

  testWidgets('SchoolErpApp updates live MaterialApp ThemeData to match restored school theme', (
    tester,
  ) async {
    final api = _MockApiClient();
    const session = Session(accessToken: 'tok', refreshToken: 'ref');
    final store = MemorySessionStore(initialSchoolCode: 'SCH0021');
    await store.write(session);

    when(() => api.get('auth/me', session: session)).thenAnswer(
      (_) async => {
        'user': {'id': 'u-t1', 'firstName': 'Demo', 'lastName': 'Teacher', 'email': 't@s.in', 'userType': 'STAFF'},
        'school': {
          'name': 'Subhasgram Vidyalaya',
          'code': 'SCH0021',
          'theme': {
            'primaryColor': '#be123c',
            'secondaryColor': '#d97706',
            'surfaceColor': '#881337',
          },
        },
        'permissions': ['leaves:holiday_view'],
      },
    );

    await tester.pumpWidget(
      SchoolErpApp(dependencies: AppDependencies(api: api, sessionStore: store)),
    );
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    const expectedCrimson = SchoolThemeColors(
      primaryHex: '#be123c',
      secondaryHex: '#d97706',
      surfaceHex: '#881337',
    );
    expect(
      materialApp.theme?.colorScheme.primary,
      AppTheme.lightFor(expectedCrimson).colorScheme.primary,
    );
  });
}
