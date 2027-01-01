import 'package:equatable/equatable.dart';

/// The signed-in user's own profile from `GET profile/me`. Parsing is lenient: a missing
/// field becomes an empty string, so a partly filled record still renders.

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : const <String, Object?>{};

String _str(Object? value) => value?.toString() ?? '';

List<String> _strings(Object? value) => [
      if (value is List)
        for (final item in value)
          if (item != null && item.toString().isNotEmpty) item.toString(),
    ];

/// Field keys the backend accepts in `PATCH profile/me`.
abstract final class ProfileField {
  static const phone = 'phone';
  static const alternatePhone = 'alternatePhone';
  static const address = 'address';
  static const guardianName = 'guardianName';
  static const guardianPhone = 'guardianPhone';
  static const guardianEmail = 'guardianEmail';
}

class MyProfile extends Equatable {
  const MyProfile({
    required this.userId,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.userType,
    this.phone = '',
    this.schoolName = '',
    this.schoolCode = '',
    this.roles = const [],
    this.locations = const [],
    this.student = const {},
    this.employee = const {},
    this.editableFields = const [],
  });

  factory MyProfile.fromJson(Map<String, Object?> json) {
    final user = _map(json['user']);
    final school = _map(json['school']);
    Map<String, String> details(Object? raw) => {
          for (final entry in _map(raw).entries)
            if (entry.value is! Map) entry.key: _str(entry.value),
        };
    return MyProfile(
      userId: _str(user['id']),
      email: _str(user['email']),
      firstName: _str(user['firstName']),
      lastName: _str(user['lastName']),
      userType: _str(user['userType']),
      phone: _str(user['phone']),
      schoolName: _str(school['name']),
      schoolCode: _str(school['code']),
      roles: _strings(json['roles']),
      locations: _strings(json['locations']),
      student: details(json['student']),
      employee: details(json['employee']),
      editableFields: _strings(json['editableFields']),
    );
  }

  final String userId;
  final String email;
  final String firstName;
  final String lastName;
  final String userType;
  final String phone;
  final String schoolName;
  final String schoolCode;
  final List<String> roles;
  final List<String> locations;

  /// Student record fields (admissionNo, className, guardianName, ...); empty for staff.
  final Map<String, String> student;

  /// Employee record fields (employeeId, designation, alternatePhone, ...); empty for students.
  final Map<String, String> employee;

  /// Which [ProfileField] keys this user may change.
  final List<String> editableFields;

  bool get isStudent => userType == 'STUDENT';

  String get fullName => '$firstName $lastName'.trim();

  String get initials {
    final value = [firstName, lastName].where((part) => part.isNotEmpty).map((part) => part[0]).join();
    return value.isEmpty ? '?' : value.toUpperCase();
  }

  bool canEdit(String field) => editableFields.contains(field);

  /// Current value of an editable field, wherever the backend keeps it.
  String valueOf(String field) {
    if (field == ProfileField.phone) return phone;
    return (isStudent ? student : employee)[field] ?? '';
  }

  @override
  List<Object?> get props => [
        userId, email, firstName, lastName, userType, phone, schoolName, schoolCode,
        roles, locations, student, employee, editableFields,
      ];
}
