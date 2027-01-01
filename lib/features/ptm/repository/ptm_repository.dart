import 'package:school_erp_app/core/network/api_client.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/ptm/data/ptm_models.dart';

/// Parent-Teacher Meetings API client (`schoolerpbackend/src/modules/ptm/`).
class PtmRepository {
  PtmRepository(this._api);

  final ApiClient _api;

  Map<String, Object?> _asMap(Object? data) {
    if (data is! Map<String, Object?>) {
      throw const ApiException(ApiException.serverMessage, kind: ApiErrorKind.server);
    }
    return data;
  }

  List<Map<String, Object?>> _asList(Object? data) {
    if (data is! List<Object?>) return const [];
    return [
      for (final item in data)
        if (item is Map<String, Object?>) item,
    ];
  }

  Future<PtmOptionsData> fetchOptions(Session session) async {
    return PtmOptionsData.fromJson(_asMap(await _api.get('ptm/options', session: session)));
  }

  Future<PtmMyTeachersData> fetchMyTeachers(Session session) async {
    return PtmMyTeachersData.fromJson(
      _asMap(await _api.get('ptm/my-teachers', session: session)),
    );
  }

  Future<List<PtmStudentOption>> fetchStudents(
    Session session, {
    required String locationId,
    String search = '',
  }) async {
    final rows = _asList(
      await _api.get(
        'ptm/students',
        session: session,
        queryParameters: {
          'locationId': locationId,
          'limit': '50',
          if (search.trim().isNotEmpty) 'search': search.trim(),
        },
      ),
    );
    return [for (final row in rows) PtmStudentOption.fromJson(row)];
  }

  Future<List<PtmRequestRecord>> fetchRequests(
    Session session, {
    String status = 'ALL',
    String search = '',
  }) async {
    final rows = _asList(
      await _api.get(
        'ptm/requests',
        session: session,
        queryParameters: {
          'limit': '50',
          if (status != 'ALL') 'status': status,
          if (search.trim().isNotEmpty) 'search': search.trim(),
        },
      ),
    );
    return [for (final row in rows) PtmRequestRecord.fromJson(row)];
  }

  Future<PtmRequestRecord> createRequest(
    Session session, {
    required String teacherId,
    String? subjectId,
    required String requestType,
    required String topic,
    required String message,
    DateTime? preferredAt,
  }) async {
    final data = await _api.post(
      'ptm/requests',
      session: session,
      body: {
        'teacherId': teacherId,
        if (subjectId != null && subjectId.isNotEmpty) 'subjectId': subjectId,
        'requestType': requestType,
        'topic': topic.trim(),
        'message': message.trim(),
        if (preferredAt != null) 'preferredAt': preferredAt.toUtc().toIso8601String(),
      },
    );
    return PtmRequestRecord.fromJson(_asMap(data));
  }

  Future<PtmRequestRecord> respondRequest(
    Session session,
    String id, {
    required String status,
    required String teacherResponse,
    DateTime? meetingStartsAt,
    String meetingVenue = '',
  }) async {
    final data = await _api.put(
      'ptm/requests/$id/respond',
      session: session,
      body: {
        'status': status,
        'teacherResponse': teacherResponse.trim(),
        'meetingStartsAt': meetingStartsAt?.toUtc().toIso8601String(),
        'meetingVenue': meetingVenue.trim(),
      },
    );
    return PtmRequestRecord.fromJson(_asMap(data));
  }

  Future<List<PtmInvitationRecord>> fetchInvitations(
    Session session, {
    String search = '',
  }) async {
    final rows = _asList(
      await _api.get(
        'ptm/invitations',
        session: session,
        queryParameters: {
          'limit': '50',
          if (search.trim().isNotEmpty) 'search': search.trim(),
        },
      ),
    );
    return [for (final row in rows) PtmInvitationRecord.fromJson(row)];
  }

  Future<List<PtmSlotOption>> fetchSlots(Session session, String invitationId) async {
    final rows = _asList(await _api.get('ptm/invitations/$invitationId/slots', session: session));
    return [for (final row in rows) PtmSlotOption.fromJson(row)];
  }

  Future<PtmInvitationRecord> bookInvitation(
    Session session,
    String id, {
    required String action,
    int? slotIndex,
    String? slotStartsAt,
    String request = '',
  }) async {
    final data = await _api.put(
      'ptm/invitations/$id/booking',
      session: session,
      body: {
        'action': action,
        'slotIndex': ?slotIndex,
        if (slotStartsAt != null && slotStartsAt.isNotEmpty) 'slotStartsAt': slotStartsAt,
        if (request.trim().isNotEmpty) 'request': request.trim(),
      },
    );
    return PtmInvitationRecord.fromJson(_asMap(data));
  }

  Future<PtmInvitationRecord> recordAttendance(
    Session session,
    String id, {
    required String attendance,
    required String discussion,
    required String followUp,
  }) async {
    final data = await _api.put(
      'ptm/invitations/$id/attendance',
      session: session,
      body: {
        'attendance': attendance,
        'discussion': discussion.trim(),
        'followUp': followUp.trim(),
      },
    );
    return PtmInvitationRecord.fromJson(_asMap(data));
  }

  Future<PtmInvitationRecord> submitMeetingFeedback(
    Session session,
    String id, {
    required String feedback,
    required String concern,
    int? satisfaction,
  }) async {
    final data = await _api.put(
      'ptm/invitations/$id/feedback',
      session: session,
      body: {
        'feedback': feedback.trim(),
        'concern': concern.trim(),
        'satisfaction': satisfaction,
      },
    );
    return PtmInvitationRecord.fromJson(_asMap(data));
  }

  Future<List<PtmReviewRecord>> fetchReviews(
    Session session, {
    String search = '',
  }) async {
    final rows = _asList(
      await _api.get(
        'ptm/reviews',
        session: session,
        queryParameters: {
          'limit': '50',
          if (search.trim().isNotEmpty) 'search': search.trim(),
        },
      ),
    );
    return [for (final row in rows) PtmReviewRecord.fromJson(row)];
  }

  Future<PtmReviewRecord> saveReview(
    Session session, {
    String? id,
    required Map<String, Object?> body,
  }) async {
    final data = id == null
        ? await _api.post('ptm/reviews', session: session, body: body)
        : await _api.put('ptm/reviews/$id', session: session, body: body);
    return PtmReviewRecord.fromJson(_asMap(data));
  }

  Future<void> submitReviewFeedback(
    Session session,
    String id, {
    required String response,
    required String concern,
    int? satisfaction,
    required bool acknowledged,
  }) async {
    await _api.put(
      'ptm/reviews/$id/feedback',
      session: session,
      body: {
        'response': response.trim(),
        'concern': concern.trim(),
        'satisfaction': satisfaction,
        'acknowledged': acknowledged,
      },
    );
  }
}
