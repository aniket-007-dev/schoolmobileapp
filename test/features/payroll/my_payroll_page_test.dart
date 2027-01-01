import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:school_erp_app/core/config/access_modules.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/auth/repository/auth_repository.dart';
import 'package:school_erp_app/features/payroll/data/payroll_models.dart';
import 'package:school_erp_app/features/payroll/pages/my_payroll_page.dart';
import 'package:school_erp_app/features/payroll/repository/payroll_repository.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockPayrollRepository extends Mock implements PayrollRepository {}

void main() {
  const session = Session(accessToken: 'tok', refreshToken: 'ref');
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
    permissions: ['payroll:self'],
  );
  const officeStaff = UserProfile(
    userId: 'staff-1',
    firstName: 'Amit',
    lastName: 'Clerk',
    email: 'staff@subvid.edu.in',
    userType: 'STAFF',
    schoolName: 'Subhasgram Vidyalaya',
    employeeId: 'EMP-02',
    designation: 'Office Staff',
    permissions: ['payroll:self'],
  );
  const student = UserProfile(
    userId: 'stu-1',
    firstName: 'Ananya',
    lastName: 'Das',
    email: 'stu@subvid.edu.in',
    userType: 'STUDENT',
    schoolName: 'Subhasgram Vidyalaya',
    permissions: ['payroll:self'],
  );
  const admin = UserProfile(
    userId: 'adm-1',
    firstName: 'School',
    lastName: 'Admin',
    email: 'admin@subvid.edu.in',
    userType: 'STAFF',
    schoolName: 'Subhasgram Vidyalaya',
    roles: [UserRoleSummary(id: 'r1', name: 'Admin', code: 'CENTRAL_ADMIN', roleKind: 'CENTRAL_ADMIN')],
    permissions: ['payroll:self', 'payroll:read'],
  );

  const sampleData = MyPayrollData(
    school: 'Subhasgram Vidyalaya',
    year: 2026,
    period: '2026-12',
    slips: [
      PayslipRecord(
        id: 'slip-1',
        staffId: 'teacher-1',
        period: '2026-12',
        gross: 35000,
        deductions: 3000,
        net: 32000,
        status: 'PAID',
        breakdown: PayrollBreakdown(
          payable: 30,
          divisor: 30,
          earnings: [PayrollLineItem(name: 'Basic Pay', amount: 35000)],
          deductions: [PayrollLineItem(name: 'PF', amount: 3000)],
        ),
      ),
    ],
    structures: [
      SalaryStructureRecord(
        id: 'str-1',
        staffId: 'teacher-1',
        effective: '2026-04',
        basic: 35000,
        previewGross: 35000,
        previewDeductions: 3000,
        previewNet: 32000,
        bank: 'SBI',
        maskedAccount: 'XXXX1234',
      ),
    ],
    balances: [
      PayrollLeaveBalance(
        leaveTypeId: 'lt-1',
        name: 'Casual Leave',
        annualLimit: 12,
        usedDays: 2,
        pendingDays: 0,
        encashedDays: 0,
        remainingDays: 10,
      ),
    ],
  );

  test('My Payroll is visible to teachers and non-teaching staff only', () {
    List<String> keysFor(UserProfile p) =>
        filterAccessModules(p).expand((g) => g.items).map((i) => i.key).toList();

    expect(keysFor(teacher), contains('my-payroll'));
    expect(keysFor(officeStaff), contains('my-payroll'));
    expect(keysFor(student), isNot(contains('my-payroll')));
    expect(keysFor(admin), isNot(contains('my-payroll')));
  });

  testWidgets('teacher sees own payslip details, structure, and leave balances', (tester) async {
    final auth = AuthSessionCubit(_MockAuthRepository())..signedIn(session, teacher);
    addTearDown(auth.close);
    final repo = _MockPayrollRepository();
    when(() => repo.fetchMyPayroll(session, any())).thenAnswer((_) async => sampleData);

    await tester.pumpWidget(
      RepositoryProvider<PayrollRepository>.value(
        value: repo,
        child: BlocProvider.value(
          value: auth,
          child: const MaterialApp(home: MyPayrollPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('My Payroll'), findsOneWidget);
    expect(find.text('₹32000'), findsWidgets);

    await tester.tap(find.text('PAID'));
    await tester.pumpAndSettle();
    expect(find.text('Basic Pay'), findsOneWidget);
    expect(find.text('PF'), findsOneWidget);
    Navigator.of(tester.element(find.text('Basic Pay'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Salary Structure'));
    await tester.pumpAndSettle();
    expect(find.textContaining('SBI XXXX1234'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Leave Balances'));
    await tester.pumpAndSettle();
    expect(find.text('Casual Leave'), findsOneWidget);
    expect(find.text('10 left'), findsOneWidget);
  });

  testWidgets('non-teaching staff can request a salary advance', (tester) async {
    final auth = AuthSessionCubit(_MockAuthRepository())..signedIn(session, officeStaff);
    addTearDown(auth.close);
    final repo = _MockPayrollRepository();
    when(() => repo.fetchMyPayroll(session, any())).thenAnswer((_) async => sampleData);
    when(
      () => repo.requestAdvance(
        session,
        period: any(named: 'period'),
        amount: 10000,
        installment: 2500,
        reason: 'Medical emergency',
      ),
    ).thenAnswer((_) async {});

    await tester.pumpWidget(
      RepositoryProvider<PayrollRepository>.value(
        value: repo,
        child: BlocProvider.value(
          value: auth,
          child: const MaterialApp(home: MyPayrollPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final advancesChip = find.widgetWithText(ChoiceChip, 'My Advances');
    await tester.ensureVisible(advancesChip);
    await tester.pumpAndSettle();
    await tester.tap(advancesChip);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request Salary Advance'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Requested Amount (₹) *'), '10000');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Monthly Installment (₹) *'),
      '2500',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Reason *'),
      'Medical emergency',
    );
    await tester.ensureVisible(find.text('Submit for Review'));
    await tester.tap(find.text('Submit for Review'));
    await tester.pumpAndSettle();

    verify(
      () => repo.requestAdvance(
        session,
        period: any(named: 'period'),
        amount: 10000,
        installment: 2500,
        reason: 'Medical emergency',
      ),
    ).called(1);
    expect(find.text('Advance request submitted for review.'), findsOneWidget);
  });
}
