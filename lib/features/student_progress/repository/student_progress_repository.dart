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

  static Map<String, Object?> _asMap(Object? value) =>
      value is Map<String, Object?> ? value : const <String, Object?>{};
}
