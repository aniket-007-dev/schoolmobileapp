import 'package:school_erp_app/core/network/api_client.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/student_progress/data/student_progress_models.dart';

/// The logged-in student's own Insights and Portfolio. The backend reads the student from
/// the session token, so these calls never send a student id.
class StudentProgressRepository {
  StudentProgressRepository(this._api);

  final ApiClient _api;

  Future<MyInsights> fetchMyInsights(Session session) async {
    final data = await _api.get('students/me/insights', session: session);
    return MyInsights.fromJson(_asMap(data));
  }

  Future<MyPortfolio> fetchMyPortfolio(Session session) async {
    final data = await _api.get('students/me/portfolio', session: session);
    return MyPortfolio.fromJson(_asMap(data));
  }

  // Staff calls. The backend checks the staff member's permission and location.

  Future<MyInsights> fetchStudentInsights(Session session, String studentId) async {
    final data = await _api.get('students/$studentId/progress/insights', session: session);
    return MyInsights.fromJson(_asMap(data));
  }

  Future<MyPortfolio> fetchStudentPortfolio(Session session, String studentId) async {
    final data = await _api.get('students/$studentId/progress/portfolio', session: session);
    return MyPortfolio.fromJson(_asMap(data));
  }

  /// Students the staff member may see, 20 at a time, optionally filtered by name or number.
  Future<({List<StudentListItem> students, bool hasMore})> searchStudents(
    Session session, {
    String search = '',
    int page = 1,
  }) async {
    const limit = 20;
    final res = await _api.getWithMeta(
      'students',
      queryParameters: {
        'page': '$page',
        'limit': '$limit',
        if (search.trim().isNotEmpty) 'search': search.trim(),
      },
      session: session,
    );
    final students = <StudentListItem>[
      if (res.data is List)
        for (final row in res.data as List<Object?>)
          if (row is Map<String, Object?>) StudentListItem.fromJson(row),
    ];
    final totalPages = res.meta['totalPages'];
    final hasMore = totalPages is num ? page < totalPages : students.length == limit;
    return (students: students, hasMore: hasMore);
  }

  Future<void> addPortfolioEntry(
    Session session,
    String studentId, {
    required String category,
    required String title,
    String description = '',
    String? eventDate,
  }) async {
    await _api.post(
      'students/$studentId/timeline',
      session: session,
      body: {
        'category': category,
        'title': title.trim(),
        if (description.trim().isNotEmpty) 'description': description.trim(),
        'eventDate': ?eventDate,
      },
    );
  }

  Future<void> deletePortfolioEntry(Session session, String studentId, String entryId) async {
    await _api.delete('students/$studentId/timeline/$entryId', session: session);
  }

  static Map<String, Object?> _asMap(Object? value) =>
      value is Map<String, Object?> ? value : const <String, Object?>{};
}
