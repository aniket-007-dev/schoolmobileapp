import 'package:equatable/equatable.dart';

/// Models for the logged-in student's own Insights (`GET students/me/insights`) and
/// Portfolio (`GET students/me/portfolio`). Parsing is lenient: a missing field becomes an
/// empty value instead of an error, so a partly filled student record still renders.

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : const <String, Object?>{};

List<Map<String, Object?>> _list(Object? value) => [
      if (value is List)
        for (final row in value)
          if (row is Map<String, Object?>) row,
    ];

String _str(Object? value) => value?.toString() ?? '';

double _num(Object? value) => value is num ? value.toDouble() : double.tryParse(_str(value)) ?? 0;

int _int(Object? value) => _num(value).round();

/// Timeline categories in display order. Matches the backend `TimelineCategory` enum.
const portfolioCategories = ['ACADEMIC', 'ACHIEVEMENT', 'ACTIVITY', 'ATTENDANCE', 'NOTE'];

String portfolioCategoryLabel(String category) => switch (category) {
      'ACADEMIC' => 'Academic',
      'ACHIEVEMENT' => 'Achievement',
      'ACTIVITY' => 'Activity',
      'ATTENDANCE' => 'Attendance',
      'NOTE' => 'Note',
      _ => category,
    };

Map<String, int> _categoryCounts(Object? value) {
  final raw = _map(value);
  return {for (final category in portfolioCategories) category: _int(raw[category])};
}

class StudentSummary extends Equatable {
  const StudentSummary({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.admissionNo = '',
    this.rollNumber = '',
    this.className = '',
    this.section = '',
    this.academicYear = '',
  });

  factory StudentSummary.fromJson(Map<String, Object?> json) => StudentSummary(
        id: _str(json['id']),
        firstName: _str(json['firstName']),
        lastName: _str(json['lastName']),
        admissionNo: _str(json['admissionNo']),
        rollNumber: _str(json['rollNumber']),
        className: _str(json['className']),
        section: _str(json['section']),
        academicYear: _str(json['academicYear']),
      );

  final String id;
  final String firstName;
  final String lastName;
  final String admissionNo;
  final String rollNumber;
  final String className;
  final String section;
  final String academicYear;

  String get fullName => '$firstName $lastName'.trim();

  String get initials {
    final letters = [firstName, lastName].where((part) => part.isNotEmpty).map((part) => part[0]);
    final value = letters.join().toUpperCase();
    return value.isEmpty ? '?' : value;
  }

  /// `Class 5 - A · 2026-27`, skipping parts that are not set.
  String get classLine {
    final classPart = [className, section].where((part) => part.isNotEmpty).join(' - ');
    return [classPart, academicYear].where((part) => part.isNotEmpty).join(' · ');
  }

  @override
  List<Object?> get props =>
      [id, firstName, lastName, admissionNo, rollNumber, className, section, academicYear];
}

class MonthlyAttendance extends Equatable {
  const MonthlyAttendance({required this.month, required this.total, required this.percent});

  factory MonthlyAttendance.fromJson(Map<String, Object?> json) => MonthlyAttendance(
        month: _str(json['month']),
        total: _int(json['total']),
        percent: _num(json['percent']),
      );

  /// `2026-07`.
  final String month;
  final int total;
  final double percent;

  @override
  List<Object?> get props => [month, total, percent];
}

class AttendanceInsight extends Equatable {
  const AttendanceInsight({
    this.percent = 0,
    this.total = 0,
    this.counts = const {},
    this.monthly = const [],
  });

  factory AttendanceInsight.fromJson(Map<String, Object?> json) => AttendanceInsight(
        percent: _num(json['percent']),
        total: _int(json['total']),
        counts: {
          for (final entry in _map(json['counts']).entries) entry.key: _int(entry.value),
        },
        monthly: _list(json['monthly']).map(MonthlyAttendance.fromJson).toList(),
      );

  final double percent;
  final int total;

  /// Records per status: PRESENT, ABSENT, LATE, HALF_DAY, EXCUSED.
  final Map<String, int> counts;
  final List<MonthlyAttendance> monthly;

  bool get isEmpty => total == 0;

  @override
  List<Object?> get props => [percent, total, counts, monthly];
}

class ExamTrendPoint extends Equatable {
  const ExamTrendPoint({required this.examId, required this.name, required this.percent, this.date = ''});

  factory ExamTrendPoint.fromJson(Map<String, Object?> json) => ExamTrendPoint(
        examId: _str(json['examId']),
        name: _str(json['name']),
        percent: _num(json['percent']),
        date: _str(json['date']),
      );

  final String examId;
  final String name;
  final double percent;
  final String date;

  @override
  List<Object?> get props => [examId, name, percent, date];
}

class SubjectScore extends Equatable {
  const SubjectScore({required this.subject, required this.percent, this.exams = 0});

  factory SubjectScore.fromJson(Map<String, Object?> json) => SubjectScore(
        subject: _str(json['subject']),
        percent: _num(json['percent']),
        exams: _int(json['exams']),
      );

  final String subject;
  final double percent;
  final int exams;

  @override
  List<Object?> get props => [subject, percent, exams];
}

class ExamInsight extends Equatable {
  const ExamInsight({this.overallPercent, this.trend = const [], this.subjects = const []});

  factory ExamInsight.fromJson(Map<String, Object?> json) => ExamInsight(
        overallPercent: json['overallPercent'] == null ? null : _num(json['overallPercent']),
        trend: _list(json['trend']).map(ExamTrendPoint.fromJson).toList(),
        subjects: _list(json['subjects']).map(SubjectScore.fromJson).toList(),
      );

  /// Null until at least one published exam has a mark for this student.
  final double? overallPercent;
  final List<ExamTrendPoint> trend;
  final List<SubjectScore> subjects;

  bool get isEmpty => overallPercent == null;

  @override
  List<Object?> get props => [overallPercent, trend, subjects];
}

class MyInsights extends Equatable {
  const MyInsights({
    required this.student,
    this.attendance = const AttendanceInsight(),
    this.exams = const ExamInsight(),
    this.portfolioTotal = 0,
    this.portfolioCategories = const {},
  });

  factory MyInsights.fromJson(Map<String, Object?> json) {
    final portfolio = _map(json['portfolio']);
    return MyInsights(
      student: StudentSummary.fromJson(_map(json['student'])),
      attendance: AttendanceInsight.fromJson(_map(json['attendance'])),
      exams: ExamInsight.fromJson(_map(json['exams'])),
      portfolioTotal: _int(portfolio['total']),
      portfolioCategories: _categoryCounts(portfolio['categories']),
    );
  }

  final StudentSummary student;
  final AttendanceInsight attendance;
  final ExamInsight exams;
  final int portfolioTotal;
  final Map<String, int> portfolioCategories;

  @override
  List<Object?> get props => [student, attendance, exams, portfolioTotal, portfolioCategories];
}

class PortfolioEntry extends Equatable {
  const PortfolioEntry({
    required this.id,
    required this.title,
    required this.category,
    this.description = '',
    this.eventDate = '',
    this.isSystem = false,
    this.createdBy = '',
    this.academicYear = '',
  });

  factory PortfolioEntry.fromJson(Map<String, Object?> json) {
    final author = _map(json['createdBy']);
    return PortfolioEntry(
      id: _str(json['id']),
      title: _str(json['title']),
      category: _str(json['category']),
      description: _str(json['description']),
      eventDate: _str(json['eventDate']),
      isSystem: _str(json['source']) == 'SYSTEM',
      createdBy: '${_str(author['firstName'])} ${_str(author['lastName'])}'.trim(),
      academicYear: _str(_map(json['academicYear'])['name']),
    );
  }

  final String id;
  final String title;
  final String category;
  final String description;
  final String eventDate;

  /// True for events the School system adds itself (enrolment, change requests).
  final bool isSystem;
  final String createdBy;
  final String academicYear;

  @override
  List<Object?> get props =>
      [id, title, category, description, eventDate, isSystem, createdBy, academicYear];
}

class MyPortfolio extends Equatable {
  const MyPortfolio({required this.student, this.entries = const [], this.categories = const {}});

  factory MyPortfolio.fromJson(Map<String, Object?> json) => MyPortfolio(
        student: StudentSummary.fromJson(_map(json['student'])),
        entries: _list(json['entries']).map(PortfolioEntry.fromJson).toList(),
        categories: _categoryCounts(json['categories']),
      );

  final StudentSummary student;
  final List<PortfolioEntry> entries;
  final Map<String, int> categories;

  @override
  List<Object?> get props => [student, entries, categories];
}


/// One row of the staff student picker, from `GET students`.
class StudentListItem extends Equatable {
  const StudentListItem({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.admissionNo = '',
    this.rollNumber = '',
    this.className = '',
    this.section = '',
  });

  factory StudentListItem.fromJson(Map<String, Object?> json) {
    final profile = _map(json['profile']);
    final schoolClass = _map(profile['schoolClass']);
    return StudentListItem(
      id: _str(json['id']),
      firstName: _str(json['firstName']),
      lastName: _str(json['lastName']),
      admissionNo: _str(profile['admissionNo']),
      rollNumber: _str(profile['rollNumber']),
      className: _str(schoolClass['name']),
      section: _str(schoolClass['section']),
    );
  }

  final String id;
  final String firstName;
  final String lastName;
  final String admissionNo;
  final String rollNumber;
  final String className;
  final String section;

  String get fullName => '$firstName $lastName'.trim();

  String get initials {
    final value = [firstName, lastName].where((part) => part.isNotEmpty).map((part) => part[0]).join();
    return value.isEmpty ? '?' : value.toUpperCase();
  }

  /// `Class 5 - A · Adm. ADM-1 · Roll 7`, skipping parts that are not set.
  String get detailLine => [
        [className, section].where((part) => part.isNotEmpty).join(' - '),
        if (admissionNo.isNotEmpty) 'Adm. $admissionNo',
        if (rollNumber.isNotEmpty) 'Roll $rollNumber',
      ].where((part) => part.isNotEmpty).join(' · ');

  @override
  List<Object?> get props => [id, firstName, lastName, admissionNo, rollNumber, className, section];
}
