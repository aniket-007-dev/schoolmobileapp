import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:school_erp_app/core/config/access_modules.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/auth/repository/auth_repository.dart';
import 'package:school_erp_app/features/ptm/data/ptm_models.dart';
import 'package:school_erp_app/features/ptm/pages/ptm_page.dart';
import 'package:school_erp_app/features/ptm/repository/ptm_repository.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockPtmRepository extends Mock implements PtmRepository {}

void main() {
  const session = Session(accessToken: 'token', refreshToken: 'refresh');
  const studentProfile = UserProfile(
    userId: 'stu-1',
    firstName: 'Demo',
    lastName: 'Student',
    email: 'student@sch0021.edu.in',
    userType: 'STUDENT',
    schoolName: 'Subhasgram Vidyalaya',
    schoolCode: 'SCH0021',
    permissions: ['ptm:read'],
  );
  const teacherProfile = UserProfile(
    userId: 'tch-1',
    firstName: 'Demo',
    lastName: 'Teacher',
    email: 'teacher@sch0021.edu.in',
    userType: 'STAFF',
    schoolName: 'Subhasgram Vidyalaya',
    schoolCode: 'SCH0021',
    employeeId: 'TCH-01',
    permissions: ['ptm:read', 'ptm:meeting', 'ptm:review'],
  );

  const sampleTeachers = PtmMyTeachersData(
    classLabel: 'Class 9 - B',
    locationId: 'loc-1',
    teachers: [
      PtmTeacherOption(
        id: 'tch-1',
        name: 'Demo Teacher',
        designation: 'Math Teacher',
        subjects: [PtmSimpleOption(id: 'sub-1', name: 'Mathematics')],
      ),
    ],
  );

  const samplePendingRequest = PtmRequestRecord(
    id: 'req-1',
    locationId: 'loc-1',
    studentId: 'stu-1',
    studentName: 'Demo Student',
    classId: 'cls-1',
    className: 'Class 9 - B',
    teacherId: 'tch-1',
    teacherName: 'Demo Teacher',
    subjectId: 'sub-1',
    subjectName: 'Mathematics',
    requestType: 'QUESTION',
    topic: 'Algebra doubt',
    message: 'Need help with quadratic equations.',
    status: 'PENDING',
  );

  Widget wrap(UserProfile profile, PtmRepository repo) {
    final auth = AuthSessionCubit(_MockAuthRepository())..signedIn(session, profile);
    addTearDown(auth.close);
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<PtmRepository>.value(value: repo),
        BlocProvider.value(value: auth),
      ],
      child: const MaterialApp(home: PtmPage()),
    );
  }

  test('Parent-Teacher Meetings appears for both student and teacher with ptm:read', () {
    final studentKeys = filterAccessModules(studentProfile)
        .expand((g) => g.items)
        .map((i) => i.key)
        .toList();
    final teacherKeys = filterAccessModules(teacherProfile)
        .expand((g) => g.items)
        .map((i) => i.key)
        .toList();
    expect(studentKeys, contains('ptm'));
    expect(teacherKeys, contains('ptm'));
  });

  testWidgets('student raises a question for an assigned teacher', (tester) async {
    final repo = _MockPtmRepository();
    var calls = 0;
    when(() => repo.fetchOptions(session))
        .thenAnswer((_) async => const PtmOptionsData(canRequest: true));
    when(() => repo.fetchMyTeachers(session)).thenAnswer((_) async => sampleTeachers);
    when(() => repo.fetchInvitations(session)).thenAnswer((_) async => const []);
    when(() => repo.fetchReviews(session)).thenAnswer((_) async => const []);
    when(() => repo.fetchRequests(session)).thenAnswer((_) async {
      calls++;
      return calls == 1 ? const [] : [samplePendingRequest];
    });
    when(
      () => repo.createRequest(
        session,
        teacherId: 'tch-1',
        subjectId: null,
        requestType: 'QUESTION',
        topic: 'Algebra doubt',
        message: 'Need help with quadratic equations.',
        preferredAt: null,
      ),
    ).thenAnswer((_) async => samplePendingRequest);

    await tester.pumpWidget(wrap(studentProfile, repo));
    await tester.pumpAndSettle();

    expect(find.text('New Request'), findsOneWidget);
    expect(find.text('Respond'), findsNothing);

    await tester.tap(find.text('New Request'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Question'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Question Subject'),
      'Algebra doubt',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Your Question'),
      'Need help with quadratic equations.',
    );
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    verify(
      () => repo.createRequest(
        session,
        teacherId: 'tch-1',
        subjectId: null,
        requestType: 'QUESTION',
        topic: 'Algebra doubt',
        message: 'Need help with quadratic equations.',
        preferredAt: null,
      ),
    ).called(1);
    expect(find.text('Algebra doubt'), findsOneWidget);
  });

  testWidgets('teacher responds to a student question and sees review action', (tester) async {
    final repo = _MockPtmRepository();
    var calls = 0;
    const answered = PtmRequestRecord(
      id: 'req-1',
      locationId: 'loc-1',
      studentId: 'stu-1',
      studentName: 'Demo Student',
      classId: 'cls-1',
      className: 'Class 9 - B',
      teacherId: 'tch-1',
      teacherName: 'Demo Teacher',
      subjectId: 'sub-1',
      subjectName: 'Mathematics',
      requestType: 'QUESTION',
      topic: 'Algebra doubt',
      message: 'Need help with quadratic equations.',
      status: 'ANSWERED',
      teacherResponse: 'We will revise chapter 4 tomorrow.',
    );

    when(() => repo.fetchOptions(session)).thenAnswer(
      (_) async => const PtmOptionsData(
        teacher: true,
        locations: [PtmSimpleOption(id: 'loc-1', name: 'Main Campus')],
      ),
    );
    when(() => repo.fetchInvitations(session)).thenAnswer((_) async => const []);
    when(() => repo.fetchReviews(session)).thenAnswer((_) async => const []);
    when(() => repo.fetchRequests(session)).thenAnswer((_) async {
      calls++;
      return calls == 1 ? [samplePendingRequest] : [answered];
    });
    when(
      () => repo.respondRequest(
        session,
        'req-1',
        status: 'ANSWERED',
        teacherResponse: 'We will revise chapter 4 tomorrow.',
        meetingStartsAt: null,
        meetingVenue: '',
      ),
    ).thenAnswer((_) async => answered);

    await tester.pumpWidget(wrap(teacherProfile, repo));
    await tester.pumpAndSettle();

    expect(find.text('Algebra doubt'), findsOneWidget);
    expect(find.text('New Request'), findsNothing);

    await tester.tap(find.text('Respond'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Response about student / meeting'),
      'We will revise chapter 4 tomorrow.',
    );
    await tester.tap(find.text('Send Response'));
    await tester.pumpAndSettle();

    expect(find.text('We will revise chapter 4 tomorrow.'), findsOneWidget);
    expect(find.text('ANSWERED'), findsOneWidget);

    await tester.tap(find.text('Reviews (0)'));
    await tester.pumpAndSettle();
    expect(find.text('Review Student'), findsOneWidget);
  });
}
