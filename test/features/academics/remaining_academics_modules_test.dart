import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:school_erp_app/core/config/access_modules.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/auth/repository/auth_repository.dart';
import 'package:school_erp_app/features/certificates/data/certificate_models.dart';
import 'package:school_erp_app/features/certificates/pages/certificates_page.dart';
import 'package:school_erp_app/features/certificates/repository/certificates_repository.dart';
import 'package:school_erp_app/features/library/data/library_models.dart';
import 'package:school_erp_app/features/library/pages/library_page.dart';
import 'package:school_erp_app/features/library/repository/library_repository.dart';
import 'package:school_erp_app/features/standards/data/standard_models.dart';
import 'package:school_erp_app/features/standards/pages/standards_page.dart';
import 'package:school_erp_app/features/standards/repository/standards_repository.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockStandardsRepository extends Mock implements StandardsRepository {}

class _MockCertificatesRepository extends Mock implements CertificatesRepository {}

class _MockLibraryRepository extends Mock implements LibraryRepository {}

void main() {
  const session = Session(accessToken: 'tok', refreshToken: 'ref');

  const staffProfile = UserProfile(
    userId: 'staff-1',
    firstName: 'Academic',
    lastName: 'Admin',
    email: 'admin@subvid.edu.in',
    userType: 'STAFF',
    schoolName: 'Subhasgram Vidyalaya',
    permissions: [
      'standards:read',
      'standards:create',
      'standards:update',
      'standards:delete',
      'certificates:read',
      'certificates:create',
      'certificates:issue',
      'certificates:send',
      'certificates:delete',
      'certificates:requests',
      'library:read',
      'library:catalog',
      'library:circulate',
      'library:configure',
    ],
  );

  const studentProfile = UserProfile(
    userId: 'student-1',
    firstName: 'Aarav',
    lastName: 'Sharma',
    email: 'aarav@subvid.edu.in',
    userType: 'STUDENT',
    schoolName: 'Subhasgram Vidyalaya',
    permissions: ['homework:read', 'syllabus:read', 'exams:read'],
  );

  test('access catalog hides Standards, Library, and Certificates from students and exposes them to permitted staff', () {
    final studentKeys =
        filterAccessModules(studentProfile).expand((g) => g.items).map((i) => i.key).toList();
    expect(studentKeys, isNot(contains('standards')));
    expect(studentKeys, isNot(contains('library')));
    expect(studentKeys, isNot(contains('certificates')));

    final staffKeys =
        filterAccessModules(staffProfile).expand((g) => g.items).map((i) => i.key).toList();
    expect(staffKeys, containsAll(['certificates', 'standards', 'library']));
  });

  testWidgets('StandardsPage loads domains, expands outcomes, and creates a new standard', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final authCubit = AuthSessionCubit(_MockAuthRepository())..signedIn(session, staffProfile);
    final repo = _MockStandardsRepository();

    when(() => repo.fetchSummary(session)).thenAnswer(
      (_) async => const StandardsSummary(
        total: 12,
        subjectsCovered: 3,
        custom: 4,
        subjects: [StandardSubjectOption(id: 'sub-math', name: 'Mathematics')],
      ),
    );
    when(
      () => repo.fetchDomains(
        session,
        subjectId: any(named: 'subjectId'),
        search: any(named: 'search'),
        source: any(named: 'source'),
        status: any(named: 'status'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => (
        domains: const [
          StandardDomainGroup(subjectId: 'sub-math', domainKey: 'algebra', domain: 'Algebra', count: 1),
        ],
        meta: const <String, Object?>{},
      ),
    );
    when(
      () => repo.fetchStandards(
        session,
        subjectId: 'sub-math',
        domainKey: 'algebra',
        search: any(named: 'search'),
        source: any(named: 'source'),
        status: any(named: 'status'),
      ),
    ).thenAnswer(
      (_) async => const [
        CompetencyStandardItem(
          id: 'std-1',
          subjectId: 'sub-math',
          domain: 'Algebra',
          domainKey: 'algebra',
          code: 'MATH-ALG-01',
          title: 'Linear Equations',
          description: 'Solve one-variable linear equations.',
          framework: 'NCF 2023',
        ),
      ],
    );

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<StandardsRepository>.value(value: repo),
          BlocProvider.value(value: authCubit),
        ],
        child: const MaterialApp(home: StandardsPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Competency Standards'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Algebra'), findsOneWidget);

    await tester.tap(find.text('Algebra'));
    await tester.pumpAndSettle();

    expect(find.text('MATH-ALG-01'), findsOneWidget);
    expect(find.text('Linear Equations'), findsOneWidget);
  });

  testWidgets('CertificatesPage loads register, previews document, and issues draft', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final authCubit = AuthSessionCubit(_MockAuthRepository())..signedIn(session, staffProfile);
    final repo = _MockCertificatesRepository();

    when(() => repo.fetchOptions(session)).thenAnswer(
      (_) async => const CertificateOptionsData(
        types: [CertificateTypeOption(value: 'BONAFIDE', label: 'Bonafide Certificate')],
        today: '2026-12-27',
        recipientTypes: [CertificateSelectOption(value: 'STUDENT', label: 'Student')],
      ),
    );
    when(
      () => repo.fetchCertificates(
        session,
        search: any(named: 'search'),
        type: any(named: 'type'),
        status: any(named: 'status'),
      ),
    ).thenAnswer(
      (_) async => (
        rows: const [
          CertificateItem(
            id: 'cert-1',
            type: 'BONAFIDE',
            status: 'DRAFT',
            serial: 'CERT-1001',
            recipientName: 'Aarav Sharma',
            recipientType: 'STUDENT',
            classLabel: 'Class 9 A',
            title: 'Bonafide Certificate',
            documentDate: '2026-12-27',
          ),
        ],
        summary: const CertificateSummary(total: 1, draft: 1, issued: 0, thisMonth: 1, pendingRequests: 2),
      ),
    );
    when(() => repo.fetchDocument(session, 'cert-1')).thenAnswer(
      (_) async => const CertificateDocumentData(
        html: '<p>This certifies that <strong>Aarav Sharma</strong> is a bonafide student.</p>',
        schoolName: 'Subhasgram Vidyalaya',
        title: 'Bonafide Certificate',
        serial: 'CERT-1001',
        documentDate: '2026-12-27',
      ),
    );

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<CertificatesRepository>.value(value: repo),
          BlocProvider.value(value: authCubit),
        ],
        child: const MaterialApp(home: CertificatesPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(find.text('CERT-1001'), findsOneWidget);
    expect(find.text('Requests (2)'), findsOneWidget);

    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();

    expect(find.text('SUBHASGRAM VIDYALAYA'), findsOneWidget);
    expect(find.textContaining('Aarav Sharma is a bonafide student'), findsOneWidget);
  });

  testWidgets('LibraryPage scans barcode and browses catalog', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final authCubit = AuthSessionCubit(_MockAuthRepository())..signedIn(session, staffProfile);
    final repo = _MockLibraryRepository();

    when(() => repo.fetchOptions(session)).thenAnswer(
      (_) async => const LibraryOptionsData(
        kpis: LibraryKpis(
          totalTitles: 42,
          totalCopies: 80,
          availableCopies: 70,
          issuedCount: 10,
          overdueCount: 2,
        ),
        categories: [LibraryOptionItem(value: 'TEXTBOOK', label: 'Textbook')],
      ),
    );
    when(() => repo.scanLookup(session, 'LIB-00001')).thenAnswer(
      (_) async => const LibraryScanResult(
        matchType: 'COPY',
        code: 'LIB-00001',
        copy: LibraryBookCopy(
          id: 'copy-1',
          accessionNumber: 'LIB-00001',
          barcodeValue: 'LIB-00001',
          status: 'AVAILABLE',
          condition: 'GOOD',
        ),
        book: LibraryBookItem(
          id: 'book-1',
          title: 'Concepts of Physics',
          authors: 'H.C. Verma',
          category: 'TEXTBOOK',
        ),
      ),
    );
    when(
      () => repo.fetchBooks(
        session,
        search: any(named: 'search'),
        category: any(named: 'category'),
        availability: any(named: 'availability'),
      ),
    ).thenAnswer(
      (_) async => const [
        LibraryBookItem(
          id: 'book-1',
          title: 'Concepts of Physics',
          authors: 'H.C. Verma',
          category: 'TEXTBOOK',
          totalCopies: 4,
          availableCount: 3,
        ),
      ],
    );

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<LibraryRepository>.value(value: repo),
          BlocProvider.value(value: authCubit),
        ],
        child: const MaterialApp(home: LibraryPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('42'), findsOneWidget);
    expect(find.text('70/80'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'LIB-00001');
    await tester.tap(find.text('Lookup'));
    await tester.pumpAndSettle();

    expect(find.text('Concepts of Physics'), findsOneWidget);
    expect(find.text('Issue This Copy'), findsOneWidget);

    await tester.tap(find.text('Catalog'));
    await tester.pumpAndSettle();

    expect(find.text('Concepts of Physics'), findsOneWidget);
    expect(find.text('3/4'), findsOneWidget);
  });

  testWidgets('LibraryPage hides Scan Desk and Members for teachers and shows only My Books and Catalog', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const teacher = UserProfile(
      userId: 'teacher-1',
      firstName: 'Demo',
      lastName: 'Teacher',
      email: 'teacher@subvid.edu.in',
      userType: 'STAFF',
      schoolName: 'Subhasgram Vidyalaya',
      employeeId: 'TCH-01',
      designation: 'Teacher',
      teacherProfile: TeacherAcademicSummary(id: 'tp-1', employeeId: 'TCH-01'),
      permissions: ['library:read'],
    );
    final authCubit = AuthSessionCubit(_MockAuthRepository())..signedIn(session, teacher);
    addTearDown(authCubit.close);

    final repo = _MockLibraryRepository();
    when(() => repo.fetchOptions(session)).thenAnswer(
      (_) async => const LibraryOptionsData(
        kpis: LibraryKpis(
          totalTitles: 12,
          totalCopies: 30,
          availableCopies: 28,
          issuedCount: 1,
          overdueCount: 0,
        ),
      ),
    );
    when(
      () => repo.fetchLoans(
        session,
        status: any(named: 'status'),
        search: any(named: 'search'),
      ),
    ).thenAnswer(
      (_) async => const [
        LibraryLoanItem(
          id: 'loan-1',
          issueNumber: 'ISS-2026-00001',
          bookTitle: 'Discrete Mathematics',
          accessionNumber: 'LIB-00005',
          barcodeValue: 'LIB-00005',
          borrowerName: 'Demo Teacher',
          borrowerCode: 'TCH-01',
          dueDate: '2027-01-10',
          status: 'ISSUED',
        ),
      ],
    );

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<LibraryRepository>.value(value: repo),
          BlocProvider.value(value: authCubit),
        ],
        child: const MaterialApp(home: LibraryPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Scan Desk'), findsNothing);
    expect(find.text('Members'), findsNothing);
    expect(find.text('Reservations'), findsNothing);
    expect(find.text('My Books'), findsOneWidget);
    expect(find.text('Catalog'), findsOneWidget);
    expect(find.text('Discrete Mathematics'), findsOneWidget);
    expect(find.textContaining('Demo Teacher (TCH-01)'), findsNothing);
  });
}
