import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/auth/repository/auth_repository.dart';
import 'package:school_erp_app/features/student_progress/data/student_progress_models.dart';
import 'package:school_erp_app/features/student_progress/pages/my_insights_page.dart';
import 'package:school_erp_app/features/student_progress/pages/my_portfolio_page.dart';
import 'package:school_erp_app/features/student_progress/pages/student_picker_page.dart';
import 'package:school_erp_app/features/student_progress/repository/student_progress_repository.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockProgressRepository extends Mock implements StudentProgressRepository {}

void main() {
  const session = Session(accessToken: 'token', refreshToken: 'refresh');

  UserProfile teacher(List<String> permissions) => UserProfile(
        userId: 'teacher-1',
        firstName: 'Riya',
        lastName: 'Das',
        email: 'riya@subvid.edu.in',
        userType: 'STAFF',
        schoolName: 'Subhasgram Vidyalaya',
        schoolCode: 'SCH0021',
        permissions: permissions,
      );

  const student = {
    'id': 'student-1',
    'firstName': 'Aarav',
    'lastName': 'Sharma',
    'className': 'Class 5',
    'section': 'A',
  };

  MyPortfolio portfolio() => MyPortfolio.fromJson(const {
        'student': student,
        'entries': [
          {'id': 'e1', 'title': 'Won science fair', 'category': 'ACHIEVEMENT', 'eventDate': '2026-08-01'},
          {
            'id': 'system-enrolled-student-1',
            'title': 'Admitted & enrolled in School',
            'category': 'ACADEMIC',
            'source': 'SYSTEM',
            'eventDate': '2026-04-01',
          },
        ],
        'categories': {'ACHIEVEMENT': 1, 'ACADEMIC': 1},
      });

  setUpAll(() => registerFallbackValue(const Session(accessToken: '', refreshToken: '')));

  Widget wrap(Widget page, StudentProgressRepository repository, UserProfile profile) {
    final authCubit = AuthSessionCubit(_MockAuthRepository())..signedIn(session, profile);
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<StudentProgressRepository>.value(value: repository),
        BlocProvider.value(value: authCubit),
      ],
      child: MaterialApp(home: page),
    );
  }

  testWidgets('picker lists students and searches the server', (tester) async {
    final repository = _MockProgressRepository();
    when(() => repository.searchStudents(session, search: '', page: 1)).thenAnswer(
      (_) async => (
        students: [StudentListItem.fromJson(const {
          'id': 'student-1',
          'firstName': 'Aarav',
          'lastName': 'Sharma',
          'profile': {'admissionNo': 'ADM-1', 'schoolClass': {'name': 'Class 5', 'section': 'A'}},
        })],
        hasMore: false,
      ),
    );
    when(() => repository.searchStudents(session, search: 'zzz', page: 1))
        .thenAnswer((_) async => (students: <StudentListItem>[], hasMore: false));

    await tester.pumpWidget(
      wrap(const StudentPickerPage(view: StudentProgressView.insights), repository, teacher(const ['student_insights:read'])),
    );
    await tester.pumpAndSettle();
    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(find.text('Class 5 - A · Adm. ADM-1'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('No student matches "zzz".'), findsOneWidget);
  });

  testWidgets('staff insights load the chosen student', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _MockProgressRepository();
    when(() => repository.fetchStudentInsights(session, 'student-1'))
        .thenAnswer((_) async => MyInsights.fromJson(const {'student': student}));

    await tester.pumpWidget(
      wrap(const MyInsightsPage(studentId: 'student-1'), repository, teacher(const ['student_insights:read'])),
    );
    await tester.pumpAndSettle();
    expect(find.text('Student Insights'), findsOneWidget);
    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(find.text('Open portfolio'), findsOneWidget);
    verifyNever(() => repository.fetchMyInsights(any()));
  });

  testWidgets('staff with create and delete can add and remove manual entries only', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _MockProgressRepository();
    when(() => repository.fetchStudentPortfolio(session, 'student-1')).thenAnswer((_) async => portfolio());
    when(() => repository.deletePortfolioEntry(session, 'student-1', 'e1')).thenAnswer((_) async {});

    await tester.pumpWidget(wrap(
      const MyPortfolioPage(studentId: 'student-1'),
      repository,
      teacher(const ['student_portfolio:read', 'student_portfolio:create', 'student_portfolio:delete']),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Add entry'), findsOneWidget);
    // Only the manual entry has a delete button; the enrolment event does not.
    expect(find.byTooltip('Delete entry'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    verify(() => repository.deletePortfolioEntry(session, 'student-1', 'e1')).called(1);
    expect(find.text('Entry deleted.'), findsOneWidget);
  });

  testWidgets('read-only staff see no add or delete', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _MockProgressRepository();
    when(() => repository.fetchStudentPortfolio(session, 'student-1')).thenAnswer((_) async => portfolio());

    await tester.pumpWidget(wrap(
      const MyPortfolioPage(studentId: 'student-1'),
      repository,
      teacher(const ['student_portfolio:read']),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Student Portfolio'), findsOneWidget);
    expect(find.text('Add entry'), findsNothing);
    expect(find.byTooltip('Delete entry'), findsNothing);
  });
}
