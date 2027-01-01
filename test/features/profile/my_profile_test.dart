import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/auth/repository/auth_repository.dart';
import 'package:school_erp_app/features/profile/data/my_profile_models.dart';
import 'package:school_erp_app/features/profile/pages/my_profile_page.dart';
import 'package:school_erp_app/features/profile/repository/profile_repository.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

void main() {
  const session = Session(accessToken: 'token', refreshToken: 'refresh');
  const userProfile = UserProfile(
    userId: 'student-1',
    firstName: 'Aarav',
    lastName: 'Sharma',
    email: 'aarav.sharma@subvid.edu.in',
    userType: 'STUDENT',
    schoolName: 'Subhasgram Vidyalaya',
    schoolCode: 'SCH0021',
  );

  MyProfile studentProfile({String phone = '9000000001', String guardianPhone = ''}) => MyProfile.fromJson({
        'user': {
          'id': 'student-1',
          'email': 'aarav.sharma@subvid.edu.in',
          'firstName': 'Aarav',
          'lastName': 'Sharma',
          'userType': 'STUDENT',
          'phone': phone,
        },
        'school': const {'name': 'Subhasgram Vidyalaya', 'code': 'SCH0021'},
        'roles': const ['Student'],
        'locations': const ['Main Campus'],
        'student': {
          'admissionNo': 'ADM-1',
          'className': 'Class 5',
          'section': 'A',
          'academicYear': '2026-27',
          'birthDate': '2015-03-05',
          'guardianName': 'Mr Sharma',
          'guardianPhone': guardianPhone,
        },
        'editableFields': const ['phone', 'address', 'guardianName', 'guardianPhone', 'guardianEmail'],
      });

  setUpAll(() => registerFallbackValue(const Session(accessToken: '', refreshToken: '')));

  Widget wrap(ProfileRepository repository) {
    final authCubit = AuthSessionCubit(_MockAuthRepository())..signedIn(session, userProfile);
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<ProfileRepository>.value(value: repository),
        BlocProvider.value(value: authCubit),
      ],
      child: const MaterialApp(home: MyProfilePage()),
    );
  }

  testWidgets('shows contact, guardian and read-only School record', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _MockProfileRepository();
    when(() => repository.fetchMyProfile(session)).thenAnswer((_) async => studentProfile());

    await tester.pumpWidget(wrap(repository));
    await tester.pumpAndSettle();

    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(find.text('9000000001'), findsOneWidget);
    expect(find.text('Mr Sharma'), findsOneWidget);
    expect(find.text('Class 5 - A'), findsOneWidget);
    expect(find.text('05 Mar 2015'), findsOneWidget);
    // Empty guardian phone, address and so on.
    expect(find.text('Not added'), findsWidgets);
  });

  testWidgets('edit validates the phone and saves only changed fields', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _MockProfileRepository();
    when(() => repository.fetchMyProfile(session)).thenAnswer((_) async => studentProfile());
    when(() => repository.updateMyProfile(session, any()))
        .thenAnswer((_) async => studentProfile(guardianPhone: '9222222222'));

    await tester.pumpWidget(wrap(repository));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit profile'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Profile'), findsOneWidget);

    // A short number is rejected before any request is sent.
    await tester.enterText(find.widgetWithText(TextFormField, 'Guardian phone'), '12345');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter exactly 10 digits without spaces or a country code.'), findsOneWidget);
    verifyNever(() => repository.updateMyProfile(any(), any()));

    await tester.enterText(find.widgetWithText(TextFormField, 'Guardian phone'), '9222222222');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    verify(() => repository.updateMyProfile(session, {'guardianPhone': '9222222222'})).called(1);
    expect(find.text('Edit Profile'), findsNothing);
    expect(find.text('Profile updated.'), findsOneWidget);
    expect(find.text('9222222222'), findsOneWidget);
  });

  testWidgets('a rejected save stays on the form and shows why', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _MockProfileRepository();
    when(() => repository.fetchMyProfile(session)).thenAnswer((_) async => studentProfile());
    when(() => repository.updateMyProfile(session, any())).thenThrow(
      const ApiException('Enter a valid email address.', kind: ApiErrorKind.rejected, statusCode: 400),
    );

    await tester.pumpWidget(wrap(repository));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Address'), 'New road');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Profile'), findsOneWidget);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });
}
