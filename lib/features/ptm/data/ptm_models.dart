import 'package:equatable/equatable.dart';

String _str(Object? v) => v?.toString() ?? '';
int _int(Object? v, [int fallback = 0]) =>
    v is int ? v : (v is num ? v.toInt() : (int.tryParse(_str(v)) ?? fallback));
int? _intOrNull(Object? v) =>
    v == null ? null : (v is int ? v : (v is num ? v.toInt() : int.tryParse(_str(v))));
double? _doubleOrNull(Object? v) =>
    v == null ? null : (v is num ? v.toDouble() : double.tryParse(_str(v)));
bool _bool(Object? v) => v == true;
Map<String, Object?> _map(Object? v) =>
    v is Map<String, Object?> ? v : const {};
List<Map<String, Object?>> _mapList(Object? v) => v is List<Object?>
    ? [for (final item in v) if (item is Map<String, Object?>) item]
    : const [];
List<String> _strList(Object? v) => v is List<Object?>
    ? [for (final item in v) if (item != null && '$item'.isNotEmpty) '$item']
    : const [];

class PtmSimpleOption extends Equatable {
  const PtmSimpleOption({
    required this.id,
    required this.name,
    this.label = '',
    this.locationId = '',
  });

  factory PtmSimpleOption.fromJson(Map<String, Object?> json) => PtmSimpleOption(
        id: _str(json['id']),
        name: _str(json['name']),
        label: _str(json['label']).isNotEmpty ? _str(json['label']) : _str(json['name']),
        locationId: _str(json['locationId']),
      );

  final String id;
  final String name;
  final String label;
  final String locationId;

  @override
  List<Object?> get props => [id, name, label, locationId];
}

class PtmOptionsData extends Equatable {
  const PtmOptionsData({
    this.manager = false,
    this.teacher = false,
    this.canRequest = false,
    this.locations = const [],
    this.classes = const [],
    this.subjects = const [],
    this.criteria = const [],
  });

  factory PtmOptionsData.fromJson(Map<String, Object?> json) => PtmOptionsData(
        manager: _bool(json['manager']),
        teacher: _bool(json['teacher']),
        canRequest: _bool(json['canRequest']),
        locations: [for (final r in _mapList(json['locations'])) PtmSimpleOption.fromJson(r)],
        classes: [for (final r in _mapList(json['classes'])) PtmSimpleOption.fromJson(r)],
        subjects: [for (final r in _mapList(json['subjects'])) PtmSimpleOption.fromJson(r)],
        criteria: _strList(json['criteria']),
      );

  final bool manager;
  final bool teacher;
  final bool canRequest;
  final List<PtmSimpleOption> locations;
  final List<PtmSimpleOption> classes;
  final List<PtmSimpleOption> subjects;
  final List<String> criteria;

  @override
  List<Object?> get props => [manager, teacher, canRequest, locations, classes, subjects, criteria];
}

class PtmTeacherOption extends Equatable {
  const PtmTeacherOption({
    required this.id,
    required this.name,
    this.designation = 'Teacher',
    this.subjects = const [],
  });

  factory PtmTeacherOption.fromJson(Map<String, Object?> json) => PtmTeacherOption(
        id: _str(json['id']),
        name: _str(json['name']),
        designation: _str(json['designation']).isEmpty ? 'Teacher' : _str(json['designation']),
        subjects: [for (final r in _mapList(json['subjects'])) PtmSimpleOption.fromJson(r)],
      );

  final String id;
  final String name;
  final String designation;
  final List<PtmSimpleOption> subjects;

  @override
  List<Object?> get props => [id, name, designation, subjects];
}

class PtmMyTeachersData extends Equatable {
  const PtmMyTeachersData({
    this.classLabel = '',
    this.locationId = '',
    this.teachers = const [],
  });

  factory PtmMyTeachersData.fromJson(Map<String, Object?> json) {
    final cls = _map(json['studentClass']);
    return PtmMyTeachersData(
      classLabel: _str(cls['label']),
      locationId: _str(json['locationId']),
      teachers: [for (final r in _mapList(json['teachers'])) PtmTeacherOption.fromJson(r)],
    );
  }

  final String classLabel;
  final String locationId;
  final List<PtmTeacherOption> teachers;

  @override
  List<Object?> get props => [classLabel, locationId, teachers];
}

class PtmStudentOption extends Equatable {
  const PtmStudentOption({
    required this.id,
    required this.name,
    this.admissionNo = '',
    this.classId = '',
    this.className = '',
  });

  factory PtmStudentOption.fromJson(Map<String, Object?> json) => PtmStudentOption(
        id: _str(json['id']),
        name: _str(json['name']),
        admissionNo: _str(json['admissionNo']),
        classId: _str(json['classId']),
        className: _str(json['className']),
      );

  final String id;
  final String name;
  final String admissionNo;
  final String classId;
  final String className;

  @override
  List<Object?> get props => [id, name, admissionNo, classId, className];
}

class PtmRequestRecord extends Equatable {
  const PtmRequestRecord({
    required this.id,
    required this.locationId,
    required this.studentId,
    required this.studentName,
    required this.classId,
    required this.className,
    required this.teacherId,
    required this.teacherName,
    this.subjectId,
    this.subjectName = '',
    required this.requestType,
    required this.topic,
    required this.message,
    this.preferredAt = '',
    required this.status,
    this.teacherResponse = '',
    this.meetingStartsAt = '',
    this.meetingVenue = '',
    this.respondedAt = '',
    this.createdAt = '',
  });

  factory PtmRequestRecord.fromJson(Map<String, Object?> json) => PtmRequestRecord(
        id: _str(json['id']),
        locationId: _str(json['locationId']),
        studentId: _str(json['studentId']),
        studentName: _str(json['studentName']),
        classId: _str(json['classId']),
        className: _str(json['className']),
        teacherId: _str(json['teacherId']),
        teacherName: _str(json['teacherName']),
        subjectId: json['subjectId'] == null ? null : _str(json['subjectId']),
        subjectName: _str(json['subjectName']),
        requestType: _str(json['requestType']).isEmpty ? 'MEETING' : _str(json['requestType']),
        topic: _str(json['topic']),
        message: _str(json['message']),
        preferredAt: _str(json['preferredAt']),
        status: _str(json['status']).isEmpty ? 'PENDING' : _str(json['status']),
        teacherResponse: _str(json['teacherResponse']),
        meetingStartsAt: _str(json['meetingStartsAt']),
        meetingVenue: _str(json['meetingVenue']),
        respondedAt: _str(json['respondedAt']),
        createdAt: _str(json['createdAt']),
      );

  final String id;
  final String locationId;
  final String studentId;
  final String studentName;
  final String classId;
  final String className;
  final String teacherId;
  final String teacherName;
  final String? subjectId;
  final String subjectName;
  final String requestType;
  final String topic;
  final String message;
  final String preferredAt;
  final String status;
  final String teacherResponse;
  final String meetingStartsAt;
  final String meetingVenue;
  final String respondedAt;
  final String createdAt;

  bool get isQuestion => requestType == 'QUESTION';
  bool get isPending => status == 'PENDING';

  @override
  List<Object?> get props => [
        id,
        status,
        teacherResponse,
        meetingStartsAt,
        meetingVenue,
        respondedAt,
        topic,
        message,
      ];
}

class PtmEventSummary extends Equatable {
  const PtmEventSummary({
    required this.id,
    required this.locationId,
    required this.teacherId,
    required this.teacherName,
    required this.title,
    required this.venue,
    required this.startsAt,
    required this.endsAt,
    required this.duration,
    this.cancelled = false,
  });

  factory PtmEventSummary.fromJson(Map<String, Object?> json) => PtmEventSummary(
        id: _str(json['id']),
        locationId: _str(json['locationId']),
        teacherId: _str(json['teacherId']),
        teacherName: _str(json['teacherName']),
        title: _str(json['title']),
        venue: _str(json['venue']),
        startsAt: _str(json['startsAt']),
        endsAt: _str(json['endsAt']),
        duration: _int(json['duration'], 15),
        cancelled: _bool(json['cancelled']),
      );

  final String id;
  final String locationId;
  final String teacherId;
  final String teacherName;
  final String title;
  final String venue;
  final String startsAt;
  final String endsAt;
  final int duration;
  final bool cancelled;

  bool get isOpen {
    if (cancelled || endsAt.isEmpty) return false;
    final end = DateTime.tryParse(endsAt);
    return end != null && end.isAfter(DateTime.now());
  }

  @override
  List<Object?> get props => [id, title, venue, startsAt, endsAt, duration, cancelled];
}

class PtmInvitationRecord extends Equatable {
  const PtmInvitationRecord({
    required this.id,
    required this.eventId,
    required this.studentId,
    required this.studentName,
    required this.classId,
    required this.className,
    required this.status,
    this.slotIndex,
    this.request = '',
    this.attendance = 'PENDING',
    this.discussion = '',
    this.followUp = '',
    this.feedback = '',
    this.concern = '',
    this.satisfaction,
    required this.event,
  });

  factory PtmInvitationRecord.fromJson(Map<String, Object?> json) => PtmInvitationRecord(
        id: _str(json['id']),
        eventId: _str(json['eventId']),
        studentId: _str(json['studentId']),
        studentName: _str(json['studentName']),
        classId: _str(json['classId']),
        className: _str(json['className']),
        status: _str(json['status']).isEmpty ? 'PENDING' : _str(json['status']),
        slotIndex: _intOrNull(json['slotIndex']),
        request: _str(json['request']),
        attendance: _str(json['attendance']).isEmpty ? 'PENDING' : _str(json['attendance']),
        discussion: _str(json['discussion']),
        followUp: _str(json['followUp']),
        feedback: _str(json['feedback']),
        concern: _str(json['concern']),
        satisfaction: _intOrNull(json['satisfaction']),
        event: PtmEventSummary.fromJson(_map(json['event'])),
      );

  final String id;
  final String eventId;
  final String studentId;
  final String studentName;
  final String classId;
  final String className;
  final String status;
  final int? slotIndex;
  final String request;
  final String attendance;
  final String discussion;
  final String followUp;
  final String feedback;
  final String concern;
  final int? satisfaction;
  final PtmEventSummary event;

  DateTime? get bookedStart {
    if (slotIndex == null || event.startsAt.isEmpty) return null;
    final start = DateTime.tryParse(event.startsAt);
    if (start == null) return null;
    return start.add(Duration(minutes: slotIndex! * event.duration));
  }

  bool get bookingOpen => event.isOpen && attendance == 'PENDING';

  @override
  List<Object?> get props => [id, status, slotIndex, attendance, discussion, followUp, feedback, event];
}

class PtmSlotOption extends Equatable {
  const PtmSlotOption({
    required this.index,
    required this.startsAt,
    required this.available,
  });

  factory PtmSlotOption.fromJson(Map<String, Object?> json) => PtmSlotOption(
        index: _int(json['index']),
        startsAt: _str(json['startsAt']),
        available: _bool(json['available']),
      );

  final int index;
  final String startsAt;
  final bool available;

  @override
  List<Object?> get props => [index, startsAt, available];
}

class PtmScoreItem extends Equatable {
  const PtmScoreItem({required this.label, required this.rating});

  factory PtmScoreItem.fromJson(Map<String, Object?> json) => PtmScoreItem(
        label: _str(json['label']),
        rating: _int(json['rating'], 3),
      );

  final String label;
  final int rating;

  Map<String, Object?> toJson() => {'label': label, 'rating': rating};

  @override
  List<Object?> get props => [label, rating];
}

class PtmReviewRecord extends Equatable {
  const PtmReviewRecord({
    required this.id,
    required this.locationId,
    required this.teacherId,
    required this.teacherName,
    required this.studentId,
    required this.studentName,
    required this.classId,
    required this.className,
    this.subjectId,
    required this.subjectName,
    this.invitationId,
    this.score,
    required this.rating,
    this.scores = const [],
    this.performance = '',
    this.strengths = '',
    this.weakTopics = '',
    this.homework = '',
    this.suggestions = '',
    this.goal = '',
    this.targetDate = '',
    this.progress = '',
    this.behaviour = '',
    this.staffNotes = '',
    this.followUp = '',
    this.published = false,
    this.response = '',
    this.concern = '',
    this.satisfaction,
    this.acknowledged = false,
    this.createdAt = '',
  });

  factory PtmReviewRecord.fromJson(Map<String, Object?> json) => PtmReviewRecord(
        id: _str(json['id']),
        locationId: _str(json['locationId']),
        teacherId: _str(json['teacherId']),
        teacherName: _str(json['teacherName']),
        studentId: _str(json['studentId']),
        studentName: _str(json['studentName']),
        classId: _str(json['classId']),
        className: _str(json['className']),
        subjectId: json['subjectId'] == null ? null : _str(json['subjectId']),
        subjectName: _str(json['subjectName']).isEmpty ? 'General review' : _str(json['subjectName']),
        invitationId: json['invitationId'] == null ? null : _str(json['invitationId']),
        score: _doubleOrNull(json['score']),
        rating: _int(json['rating'], 3),
        scores: [for (final r in _mapList(json['scores'])) PtmScoreItem.fromJson(r)],
        performance: _str(json['performance']),
        strengths: _str(json['strengths']),
        weakTopics: _str(json['weakTopics']),
        homework: _str(json['homework']),
        suggestions: _str(json['suggestions']),
        goal: _str(json['goal']),
        targetDate: _str(json['targetDate']),
        progress: _str(json['progress']),
        behaviour: _str(json['behaviour']),
        staffNotes: _str(json['staffNotes']),
        followUp: _str(json['followUp']),
        published: _bool(json['published']),
        response: _str(json['response']),
        concern: _str(json['concern']),
        satisfaction: _intOrNull(json['satisfaction']),
        acknowledged: _bool(json['acknowledged']),
        createdAt: _str(json['createdAt']),
      );

  final String id;
  final String locationId;
  final String teacherId;
  final String teacherName;
  final String studentId;
  final String studentName;
  final String classId;
  final String className;
  final String? subjectId;
  final String subjectName;
  final String? invitationId;
  final double? score;
  final int rating;
  final List<PtmScoreItem> scores;
  final String performance;
  final String strengths;
  final String weakTopics;
  final String homework;
  final String suggestions;
  final String goal;
  final String targetDate;
  final String progress;
  final String behaviour;
  final String staffNotes;
  final String followUp;
  final bool published;
  final String response;
  final String concern;
  final int? satisfaction;
  final bool acknowledged;
  final String createdAt;

  @override
  List<Object?> get props => [
        id,
        rating,
        score,
        published,
        response,
        satisfaction,
        acknowledged,
        goal,
        progress,
        followUp,
      ];
}
