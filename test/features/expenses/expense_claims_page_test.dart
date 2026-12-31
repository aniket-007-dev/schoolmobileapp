import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:school_erp_app/core/config/access_modules.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/auth/repository/auth_repository.dart';
import 'package:school_erp_app/features/expenses/data/expense_models.dart';
import 'package:school_erp_app/features/expenses/pages/expense_claims_page.dart';
import 'package:school_erp_app/features/expenses/repository/expense_repository.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockExpenseRepository extends Mock implements ExpenseRepository {}

void main() {
  const session = Session(accessToken: 'tok', refreshToken: 'ref');
  const options = ExpenseOptionsData(
    categories: [
      ExpenseOptionItem(value: 'TRAVEL', label: 'Travel & Conveyance'),
      ExpenseOptionItem(value: 'SUPPLIES', label: 'Classroom & Office Supplies'),
    ],
    paymentModes: [
      ExpenseOptionItem(value: 'PERSONAL_UPI', label: 'Personal UPI'),
      ExpenseOptionItem(value: 'CASH', label: 'Cash'),
    ],
    reimbursementMethods: [
      ExpenseOptionItem(value: 'BANK_TRANSFER', label: 'Bank Transfer / NEFT'),
    ],
    locations: [
      ExpenseLocationOption(id: 'loc-1', name: 'Main Campus', code: 'MAIN', isPrimary: true),
    ],
    capabilities: ExpenseCapabilities(canClaim: true),
  );

  const teacherProfile = UserProfile(
    userId: 'teacher-1',
    firstName: 'Demo',
    lastName: 'Teacher',
    email: 'teacher@subvid.edu.in',
    userType: 'STAFF',
    schoolName: 'Subhasgram Vidyalaya',
    employeeId: 'TCH-01',
    designation: 'Teacher',
    teacherProfile: TeacherAcademicSummary(id: 'tp-1', employeeId: 'TCH-01'),
    permissions: ['expenses:self'],
  );

  const officeStaffProfile = UserProfile(
    userId: 'staff-1',
    firstName: 'Amit',
    lastName: 'Clerk',
    email: 'staff@subvid.edu.in',
    userType: 'STAFF',
    schoolName: 'Subhasgram Vidyalaya',
    employeeId: 'EMP-02',
    designation: 'Office Staff',
    permissions: ['expenses:self'],
  );

  const studentProfile = UserProfile(
    userId: 'stu-1',
    firstName: 'Ananya',
    lastName: 'Das',
    email: 'stu@subvid.edu.in',
    userType: 'STUDENT',
    schoolName: 'Subhasgram Vidyalaya',
    permissions: ['homework:read'],
  );

  ExpenseClaimsPageData buildPageData(List<ExpenseClaimRecord> items) {
    return ExpenseClaimsPageData(
      items: items,
      summary: ExpenseClaimSummary(
        awaitingApprovalAmount: items
            .where((c) => c.status == 'SUBMITTED')
            .fold(0, (sum, c) => sum + c.amount),
        awaitingApprovalCount: items.where((c) => c.status == 'SUBMITTED').length,
        countsByStatus: {
          'ALL': items.length,
          'DRAFT': items.where((c) => c.status == 'DRAFT').length,
          'SUBMITTED': items.where((c) => c.status == 'SUBMITTED').length,
          'APPROVED': items.where((c) => c.status == 'APPROVED').length,
          'REJECTED': items.where((c) => c.status == 'REJECTED').length,
          'PAID': items.where((c) => c.status == 'PAID').length,
        },
      ),
      capabilities: const ExpenseCapabilities(canClaim: true),
    );
  }

  test('Expense Claims is visible to teachers and non-teaching staff, hidden from students', () {
    final teacherKeys =
        filterAccessModules(teacherProfile).expand((g) => g.items).map((i) => i.key).toList();
    final staffKeys =
        filterAccessModules(officeStaffProfile).expand((g) => g.items).map((i) => i.key).toList();
    final studentKeys =
        filterAccessModules(studentProfile).expand((g) => g.items).map((i) => i.key).toList();

    expect(teacherKeys, contains('expense-claims'));
    expect(staffKeys, contains('expense-claims'));
    expect(studentKeys, isNot(contains('expense-claims')));
  });

  testWidgets('teacher sees only own claims, creates and submits a new claim', (tester) async {
    final authCubit = AuthSessionCubit(_MockAuthRepository())..signedIn(session, teacherProfile);
    addTearDown(authCubit.close);

    final repo = _MockExpenseRepository();
    when(() => repo.fetchOptions(session)).thenAnswer((_) async => options);

    final claims = <ExpenseClaimRecord>[
      const ExpenseClaimRecord(
        id: 'claim-1',
        claimNumber: 'EXP-2026-0001',
        employeeId: 'teacher-1',
        title: 'Lab glassware',
        category: 'SUPPLIES',
        expenseDate: '2026-12-20',
        amount: 450,
        paymentMode: 'PERSONAL_UPI',
        description: 'Bought beakers for Class 9 science lab',
        status: 'DRAFT',
      ),
      const ExpenseClaimRecord(
        id: 'claim-2',
        claimNumber: 'EXP-2026-0002',
        employeeId: 'teacher-1',
        title: 'Auto fare for exam duty',
        category: 'TRAVEL',
        expenseDate: '2026-12-22',
        amount: 200,
        paymentMode: 'CASH',
        description: 'Travel to regional exam center',
        status: 'REJECTED',
        rejectionReason: 'Please attach fare receipt',
      ),
    ];

    when(
      () => repo.fetchMyClaims(
        session,
        status: any(named: 'status'),
        category: any(named: 'category'),
        search: any(named: 'search'),
      ),
    ).thenAnswer((_) async => buildPageData(claims));

    when(
      () => repo.createClaim(
        session,
        title: any(named: 'title'),
        category: any(named: 'category'),
        expenseDate: any(named: 'expenseDate'),
        amount: any(named: 'amount'),
        paymentMode: any(named: 'paymentMode'),
        description: any(named: 'description'),
        locationId: any(named: 'locationId'),
        merchantName: any(named: 'merchantName'),
        receiptNumber: any(named: 'receiptNumber'),
        receiptUrl: any(named: 'receiptUrl'),
        submitNow: true,
      ),
    ).thenAnswer((_) async {
      const created = ExpenseClaimRecord(
        id: 'claim-3',
        claimNumber: 'EXP-2026-0003',
        employeeId: 'teacher-1',
        title: 'Chart papers',
        category: 'TRAVEL',
        expenseDate: '2026-12-31',
        amount: 320,
        paymentMode: 'PERSONAL_UPI',
        description: 'Classroom charts and markers',
        status: 'SUBMITTED',
      );
      claims.insert(0, created);
      return created;
    });

    await tester.pumpWidget(
      RepositoryProvider<ExpenseRepository>.value(
        value: repo,
        child: BlocProvider.value(
          value: authCubit,
          child: const MaterialApp(home: ExpenseClaimsPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('My Expense Claims'), findsOneWidget);
    expect(find.text('Lab glassware'), findsOneWidget);
    expect(find.text('Rejected: Please attach fare receipt'), findsOneWidget);

    await tester.tap(find.text('New Claim'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Title *'), 'Chart papers');
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount (₹) *'), '320');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Description *'),
      'Classroom charts and markers',
    );
    await tester.ensureVisible(find.text('Submit Claim'));
    await tester.tap(find.text('Submit Claim'));
    await tester.pumpAndSettle();

    expect(find.text('Chart papers'), findsOneWidget);
    expect(find.text('Expense claim submitted for approval.'), findsOneWidget);
  });

  testWidgets('non-teaching staff can view and submit draft claim', (tester) async {
    final authCubit = AuthSessionCubit(_MockAuthRepository())
      ..signedIn(session, officeStaffProfile);
    addTearDown(authCubit.close);

    final repo = _MockExpenseRepository();
    when(() => repo.fetchOptions(session)).thenAnswer((_) async => options);
    when(
      () => repo.fetchMyClaims(
        session,
        status: any(named: 'status'),
        category: any(named: 'category'),
        search: any(named: 'search'),
      ),
    ).thenAnswer(
      (_) async => buildPageData(const [
        ExpenseClaimRecord(
          id: 'staff-claim-1',
          claimNumber: 'EXP-2026-0010',
          employeeId: 'staff-1',
          title: 'Printer toner refill',
          category: 'SUPPLIES',
          expenseDate: '2026-12-28',
          amount: 850,
          paymentMode: 'CASH',
          description: 'Refilled office laser printer cartridge',
          status: 'DRAFT',
        ),
      ]),
    );
    when(() => repo.submitClaim(session, 'staff-claim-1')).thenAnswer(
      (_) async => const ExpenseClaimRecord(
        id: 'staff-claim-1',
        claimNumber: 'EXP-2026-0010',
        employeeId: 'staff-1',
        title: 'Printer toner refill',
        category: 'SUPPLIES',
        expenseDate: '2026-12-28',
        amount: 850,
        paymentMode: 'CASH',
        description: 'Refilled office laser printer cartridge',
        status: 'SUBMITTED',
      ),
    );

    await tester.pumpWidget(
      RepositoryProvider<ExpenseRepository>.value(
        value: repo,
        child: BlocProvider.value(
          value: authCubit,
          child: const MaterialApp(home: ExpenseClaimsPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Printer toner refill'), findsOneWidget);
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Submit'),
      ),
    );
    await tester.pumpAndSettle();

    verify(() => repo.submitClaim(session, 'staff-claim-1')).called(1);
  });
}
