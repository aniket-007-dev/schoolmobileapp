import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/ptm/data/ptm_models.dart';
import 'package:school_erp_app/features/ptm/repository/ptm_repository.dart';

enum PtmTab { requests, meetings, reviews }

class PtmState extends Equatable {
  const PtmState({
    this.loading = false,
    this.submitting = false,
    this.error = '',
    this.notice = '',
    this.activeTab = PtmTab.requests,
    this.statusFilter = 'ALL',
    this.options = const PtmOptionsData(),
    this.myTeachers = const PtmMyTeachersData(),
    this.requests = const [],
    this.invitations = const [],
    this.reviews = const [],
  });

  final bool loading;
  final bool submitting;
  final String error;
  final String notice;
  final PtmTab activeTab;
  final String statusFilter;
  final PtmOptionsData options;
  final PtmMyTeachersData myTeachers;
  final List<PtmRequestRecord> requests;
  final List<PtmInvitationRecord> invitations;
  final List<PtmReviewRecord> reviews;

  int get pendingRequestCount => requests.where((r) => r.status == 'PENDING').length;
  int get scheduledCount =>
      requests.where((r) => r.status == 'SCHEDULED').length +
      invitations.where((i) => !i.event.cancelled && i.status == 'CONFIRMED').length;
  int get answeredCount =>
      requests.where((r) => r.status == 'ANSWERED' || r.status == 'CLOSED').length;

  List<PtmRequestRecord> get filteredRequests {
    if (statusFilter == 'ALL') return requests;
    return requests.where((r) => r.status == statusFilter).toList(growable: false);
  }

  PtmState copyWith({
    bool? loading,
    bool? submitting,
    String? error,
    String? notice,
    PtmTab? activeTab,
    String? statusFilter,
    PtmOptionsData? options,
    PtmMyTeachersData? myTeachers,
    List<PtmRequestRecord>? requests,
    List<PtmInvitationRecord>? invitations,
    List<PtmReviewRecord>? reviews,
  }) =>
      PtmState(
        loading: loading ?? this.loading,
        submitting: submitting ?? this.submitting,
        error: error ?? this.error,
        notice: notice ?? this.notice,
        activeTab: activeTab ?? this.activeTab,
        statusFilter: statusFilter ?? this.statusFilter,
        options: options ?? this.options,
        myTeachers: myTeachers ?? this.myTeachers,
        requests: requests ?? this.requests,
        invitations: invitations ?? this.invitations,
        reviews: reviews ?? this.reviews,
      );

  @override
  List<Object?> get props => [
        loading,
        submitting,
        error,
        notice,
        activeTab,
        statusFilter,
        options,
        myTeachers,
        requests,
        invitations,
        reviews,
      ];
}

class PtmCubit extends Cubit<PtmState> {
  PtmCubit(this._repo, this._auth) : super(const PtmState());

  final PtmRepository _repo;
  final AuthSessionCubit _auth;

  Session? get _session => _auth.state.session;
  bool get isStudent => _auth.state.profile?.isStudent == true;

  void selectTab(PtmTab tab) => emit(state.copyWith(activeTab: tab));

  void setStatusFilter(String status) => emit(state.copyWith(statusFilter: status));

  void clearNotice() {
    if (state.notice.isEmpty) return;
    emit(state.copyWith(notice: ''));
  }

  Future<void> load({bool silent = false}) async {
    final session = _session;
    if (session == null) return;
    if (!silent) emit(state.copyWith(loading: true, error: ''));
    try {
      final results = await Future.wait<Object>([
        _repo.fetchOptions(session),
        _repo.fetchRequests(session),
        _repo.fetchInvitations(session),
        _repo.fetchReviews(session),
        if (isStudent) _repo.fetchMyTeachers(session),
      ]);
      if (isClosed) return;
      emit(
        state.copyWith(
          loading: false,
          error: '',
          options: results[0] as PtmOptionsData,
          requests: results[1] as List<PtmRequestRecord>,
          invitations: results[2] as List<PtmInvitationRecord>,
          reviews: results[3] as List<PtmReviewRecord>,
          myTeachers: isStudent ? results[4] as PtmMyTeachersData : state.myTeachers,
        ),
      );
    } catch (err) {
      if (isClosed) return;
      emit(
        state.copyWith(
          loading: false,
          error: err is ApiException ? err.message : 'Unable to load Parent-Teacher Meetings.',
        ),
      );
    }
  }

  Future<List<PtmSlotOption>> loadSlots(String invitationId) {
    final session = _session;
    if (session == null) return Future.value(const []);
    return _repo.fetchSlots(session, invitationId);
  }

  Future<List<PtmStudentOption>> loadStudents(String locationId, {String search = ''}) {
    final session = _session;
    if (session == null) return Future.value(const []);
    return _repo.fetchStudents(session, locationId: locationId, search: search);
  }

  Future<String?> createRequest({
    required String teacherId,
    String? subjectId,
    required String requestType,
    required String topic,
    required String message,
    DateTime? preferredAt,
  }) =>
      _mutate(
        () => _repo.createRequest(
          _session!,
          teacherId: teacherId,
          subjectId: subjectId,
          requestType: requestType,
          topic: topic,
          message: message,
          preferredAt: preferredAt,
        ),
        requestType == 'QUESTION' ? 'Question sent to teacher.' : 'Meeting request submitted.',
      );

  Future<String?> respondRequest(
    String id, {
    required String status,
    required String teacherResponse,
    DateTime? meetingStartsAt,
    String meetingVenue = '',
  }) =>
      _mutate(
        () => _repo.respondRequest(
          _session!,
          id,
          status: status,
          teacherResponse: teacherResponse,
          meetingStartsAt: meetingStartsAt,
          meetingVenue: meetingVenue,
        ),
        status == 'SCHEDULED' ? 'Meeting scheduled and student notified.' : 'Response saved.',
      );

  Future<String?> bookInvitation(
    String id, {
    required String action,
    int? slotIndex,
    String? slotStartsAt,
    String request = '',
  }) =>
      _mutate(
        () => _repo.bookInvitation(
          _session!,
          id,
          action: action,
          slotIndex: slotIndex,
          slotStartsAt: slotStartsAt,
          request: request,
        ),
        'Meeting booking updated.',
      );

  Future<String?> recordAttendance(
    String id, {
    required String attendance,
    required String discussion,
    required String followUp,
  }) =>
      _mutate(
        () => _repo.recordAttendance(
          _session!,
          id,
          attendance: attendance,
          discussion: discussion,
          followUp: followUp,
        ),
        'Meeting notes saved.',
      );

  Future<String?> submitMeetingFeedback(
    String id, {
    required String feedback,
    required String concern,
    int? satisfaction,
  }) =>
      _mutate(
        () => _repo.submitMeetingFeedback(
          _session!,
          id,
          feedback: feedback,
          concern: concern,
          satisfaction: satisfaction,
        ),
        'Feedback submitted.',
      );

  Future<String?> saveReview({String? id, required Map<String, Object?> body}) => _mutate(
        () => _repo.saveReview(_session!, id: id, body: body),
        body['published'] == true ? 'Student review published.' : 'Draft review saved.',
      );

  Future<String?> submitReviewFeedback(
    String id, {
    required String response,
    required String concern,
    int? satisfaction,
    required bool acknowledged,
  }) =>
      _mutate(
        () => _repo.submitReviewFeedback(
          _session!,
          id,
          response: response,
          concern: concern,
          satisfaction: satisfaction,
          acknowledged: acknowledged,
        ),
        'Response submitted.',
      );

  Future<String?> _mutate(Future<Object?> Function() action, String successMessage) async {
    if (_session == null || state.submitting) return 'Please wait...';
    emit(state.copyWith(submitting: true, notice: ''));
    try {
      await action();
      if (isClosed) return null;
      emit(state.copyWith(submitting: false, notice: successMessage));
      await load(silent: true);
      return null;
    } catch (err) {
      if (isClosed) return 'Request failed.';
      final message = err is ApiException ? err.message : 'Unable to save changes. Please retry.';
      emit(state.copyWith(submitting: false, notice: message));
      return message;
    }
  }
}
