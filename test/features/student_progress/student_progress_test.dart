import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/core/widgets/charts.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/auth/repository/auth_repository.dart';
import 'package:school_erp_app/features/student_progress/data/student_progress_models.dart';
import 'package:school_erp_app/features/student_progress/pages/my_insights_page.dart';
import 'package:school_erp_app/features/student_progress/pages/my_portfolio_page.dart';
import 'package:school_erp_app/features/student_progress/repository/student_progress_repository.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockProgressRepository extends Mock implements StudentProgressRepository {}

void main() {
  const session = Session(accessToken: 'token', refreshToken: 'refresh');
  const studentProfile = UserProfile(
    userId: 'student-1',
    firstName: 'Aarav',
    lastName: 'Sharma',
    email: 'aarav.sharma@subvid.edu.in',
    userType: 'STUDENT',
    schoolName: 'Subhasgram Vidyalaya',
    schoolCode: 'SCH0021',
  );

  final insightsJson = <String, Object?>{
    'student': {
      'id': 'student-1',
      'firstName': 'Aarav',
      'lastName': 'Sharma',
      'admissionNo': 'ADM-1',
      'rollNumber': '7',
      'className': 'Class 5',
      'section': 'A',
      'academicYear': '2026-27',
    },
    'attendance': {
      'percent': 62.5,
      'total': 4,
      'counts': {'PRESENT': 1, 'ABSENT': 1, 'LATE': 1, 'HALF_DAY': 1, 'EXCUSED': 0},
      'monthly': [
        {'month': '2026-07', 'total': 2, 'percent': 50},
        {'month': '2026-08', 'total': 2, 'percent': 75},
      ],
    },
    'exams': {
      'overallPercent': 40,
      'trend': [
        {'examId': 'exam-1', 'name': 'Unit Test 1', 'percent': 40, 'date': '2026-07-10'},
      ],
      'subjects': [
        {'subject': 'Maths', 'percent': 80, 'exams': 1},
        {'subject': 'Science', 'percent': 0, 'exams': 1},
      ],
    },
    'portfolio': {
      'total': 2,
      'categories': {'ACHIEVEMENT': 2},
    },
  };

  Widget wrap(Widget page, StudentProgressRepository repository) {
    final authCubit = AuthSessionCubit(_MockAuthRepository())..signedIn(session, studentProfile);
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<StudentProgressRepository>.value(value: repository),
        BlocProvider.value(value: authCubit),
      ],
      child: MaterialApp(home: page),
    );
  }

  group('models', () {
    test('parse insights and fill every portfolio category', () {
      final insights = MyInsights.fromJson(insightsJson);
      expect(insights.student.classLine, 'Class 5 - A · 2026-27');
      expect(insights.attendance.monthly.last.percent, 75);
      expect(insights.exams.subjects.first.subject, 'Maths');
      expect(insights.portfolioCategories, {
        'ACADEMIC': 0,
        'ACHIEVEMENT': 2,
        'ACTIVITY': 0,
        'ATTENDANCE': 0,
        'NOTE': 0,
      });
    });

    test('treat a student with no published exam as empty', () {
      final insights = MyInsights.fromJson(const {
        'student': {'firstName': 'A'},
        'exams': {'overallPercent': null},
      });
      expect(insights.exams.isEmpty, isTrue);
      expect(insights.attendance.isEmpty, isTrue);
    });

    test('formatPercent drops a trailing .0', () {
      expect(formatPercent(80), '80%');
      expect(formatPercent(62.5), '62.5%');
    });
  });

  testWidgets('My Insights shows attendance, exam and portfolio charts', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _MockProgressRepository();
    when(() => repository.fetchMyInsights(session))
        .thenAnswer((_) async => MyInsights.fromJson(insightsJson));

    await tester.pumpWidget(wrap(const MyInsightsPage(), repository));
    await tester.pumpAndSettle();

    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(find.text('Attendance'), findsWidgets);
    expect(find.byType(DonutChart), findsNWidgets(2));
    expect(find.text('Jul 26'), findsOneWidget);
    expect(find.text('Unit Test 1'), findsOneWidget);
    expect(find.text('Maths'), findsOneWidget);
    expect(find.text('Open my portfolio'), findsOneWidget);
  });

  testWidgets('My Insights shows the error and retries', (tester) async {
    final repository = _MockProgressRepository();
    var calls = 0;
    when(() => repository.fetchMyInsights(session)).thenAnswer((_) async {
      calls++;
      if (calls == 1) {
        throw const ApiException(ApiException.offlineMessage, kind: ApiErrorKind.offline);
      }
      return MyInsights.fromJson(insightsJson);
    });

    await tester.pumpWidget(wrap(const MyInsightsPage(), repository));
    await tester.pumpAndSettle();
    expect(find.text(ApiException.offlineMessage), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(calls, 2);
  });

  testWidgets('My Portfolio filters the timeline by category', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _MockProgressRepository();
    when(() => repository.fetchMyPortfolio(session)).thenAnswer(
      (_) async => MyPortfolio.fromJson({
        'student': insightsJson['student'],
        'entries': const [
          {'id': 'e1', 'title': 'Won science fair', 'category': 'ACHIEVEMENT', 'eventDate': '2026-08-01'},
          {
            'id': 'e2',
            'title': 'Admitted & enrolled in School',
            'category': 'ACADEMIC',
            'source': 'SYSTEM',
            'eventDate': '2026-04-01',
          },
        ],
        'categories': const {'ACHIEVEMENT': 1, 'ACADEMIC': 1},
      }),
    );

    await tester.pumpWidget(wrap(const MyPortfolioPage(), repository));
    await tester.pumpAndSettle();
    expect(find.text('Won science fair'), findsOneWidget);
    expect(find.text('Admitted & enrolled in School'), findsOneWidget);

    // The chip row scrolls sideways, so bring the chip on screen first.
    await tester.ensureVisible(find.text('Achievement (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Achievement (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Won science fair'), findsOneWidget);
    expect(find.text('Admitted & enrolled in School'), findsNothing);
  });
}
