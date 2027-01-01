import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/features/ptm/bloc/ptm_cubit.dart';
import 'package:school_erp_app/features/ptm/data/ptm_models.dart';

String formatPtmDateTime(String iso) {
  if (iso.isEmpty) return '';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return iso;
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final h24 = dt.hour;
  final ampm = h24 >= 12 ? 'PM' : 'AM';
  final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
  final mm = dt.minute.toString().padLeft(2, '0');
  return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $h12:$mm $ampm';
}

String formatPtmDateOnly(DateTime dt) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
}

Future<DateTime?> pickPtmDateTime(BuildContext context, {DateTime? initial}) async {
  final now = DateTime.now();
  final base = initial != null && initial.isAfter(now) ? initial : now.add(const Duration(days: 1));
  final date = await showDatePicker(
    context: context,
    useRootNavigator: true,
    initialDate: DateTime(base.year, base.month, base.day),
    firstDate: DateTime(now.year, now.month, now.day),
    lastDate: DateTime(now.year + 2, 12, 31),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: base.hour.clamp(8, 18), minute: 0),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

class PtmStatusBadge extends StatelessWidget {
  const PtmStatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status.toUpperCase()) {
      'SCHEDULED' || 'CONFIRMED' || 'PUBLISHED' || 'PRESENT' => (
          const Color(0xFFDDF1E4),
          const Color(0xFF1D6242),
        ),
      'ANSWERED' => (const Color(0xFFE8F1FD), const Color(0xFF245494)),
      'DECLINED' || 'CANCELLED' || 'ABSENT' => (
          const Color(0xFFFCE9F0),
          const Color(0xFF8D3256),
        ),
      'CLOSED' || 'DRAFT' => (
          Theme.of(context).colorScheme.surfaceContainerHighest,
          Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      _ => (const Color(0xFFFDEEE0), const Color(0xFF9C5123)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        status.replaceAll('_', ' '),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// Student form: apply for a PTM meeting or raise a question to a teacher assigned to their class.
class StudentPtmRequestSheet extends StatefulWidget {
  const StudentPtmRequestSheet({super.key, required this.teachers});

  final List<PtmTeacherOption> teachers;

  @override
  State<StudentPtmRequestSheet> createState() => _StudentPtmRequestSheetState();
}

class _StudentPtmRequestSheetState extends State<StudentPtmRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  final _topicCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  String _requestType = 'MEETING';
  late String _teacherId = widget.teachers.first.id;
  String? _subjectId;
  DateTime? _preferredAt;
  bool _saving = false;

  PtmTeacherOption get _selectedTeacher =>
      widget.teachers.firstWhere((t) => t.id == _teacherId, orElse: () => widget.teachers.first);

  @override
  void dispose() {
    _topicCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true || _saving) return;
    setState(() => _saving = true);
    final error = await context.read<PtmCubit>().createRequest(
          teacherId: _teacherId,
          subjectId: _subjectId,
          requestType: _requestType,
          topic: _topicCtrl.text,
          message: _messageCtrl.text,
          preferredAt: _requestType == 'MEETING' ? _preferredAt : null,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (error == null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final subjects = _selectedTeacher.subjects;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _requestType == 'QUESTION' ? 'Ask a Teacher' : 'Apply for Meeting',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'MEETING',
                    label: Text('Meeting'),
                    icon: Icon(Icons.event_outlined),
                  ),
                  ButtonSegment(
                    value: 'QUESTION',
                    label: Text('Question'),
                    icon: Icon(Icons.help_outline),
                  ),
                ],
                selected: {_requestType},
                onSelectionChanged: (values) => setState(() => _requestType = values.first),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _teacherId,
                decoration: const InputDecoration(labelText: 'Teacher'),
                items: [
                  for (final teacher in widget.teachers)
                    DropdownMenuItem(
                      value: teacher.id,
                      child: Text(teacher.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _teacherId = value;
                    _subjectId = null;
                  });
                },
              ),
              if (subjects.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _subjectId ?? '',
                  decoration: const InputDecoration(labelText: 'Subject (Optional)'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('General')),
                    for (final sub in subjects)
                      DropdownMenuItem(value: sub.id, child: Text(sub.name)),
                  ],
                  onChanged: (value) =>
                      setState(() => _subjectId = (value == null || value.isEmpty) ? null : value),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _topicCtrl,
                maxLength: 150,
                decoration: InputDecoration(
                  labelText: _requestType == 'QUESTION' ? 'Question Subject' : 'Meeting Topic',
                  hintText: _requestType == 'QUESTION'
                      ? 'e.g. Doubt in Chapter 4'
                      : 'e.g. Discuss term progress',
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a topic.' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _messageCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: _requestType == 'QUESTION' ? 'Your Question' : 'Reason / Details',
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter details.' : null,
              ),
              if (_requestType == 'MEETING') ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await pickPtmDateTime(context, initial: _preferredAt);
                    if (picked != null && mounted) setState(() => _preferredAt = picked);
                  },
                  icon: const Icon(Icons.schedule_outlined),
                  label: Text(
                    _preferredAt == null
                        ? 'Preferred Date & Time (Optional)'
                        : formatPtmDateTime(_preferredAt!.toIso8601String()),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Submitting...' : 'Submit'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Teacher response sheet for a student's meeting request or question.
class TeacherRespondRequestSheet extends StatefulWidget {
  const TeacherRespondRequestSheet({super.key, required this.request});

  final PtmRequestRecord request;

  @override
  State<TeacherRespondRequestSheet> createState() => _TeacherRespondRequestSheetState();
}

class _TeacherRespondRequestSheetState extends State<TeacherRespondRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _responseCtrl = TextEditingController(text: widget.request.teacherResponse);
  late final _venueCtrl = TextEditingController(text: widget.request.meetingVenue);
  late String _status = widget.request.isQuestion ? 'ANSWERED' : 'SCHEDULED';
  late DateTime? _meetingStartsAt = DateTime.tryParse(widget.request.meetingStartsAt)?.toLocal() ??
      DateTime.tryParse(widget.request.preferredAt)?.toLocal();
  String _timeError = '';
  bool _saving = false;

  @override
  void dispose() {
    _responseCtrl.dispose();
    _venueCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true || _saving) return;
    if (_status == 'SCHEDULED') {
      if (_meetingStartsAt == null || !_meetingStartsAt!.isAfter(DateTime.now())) {
        setState(() => _timeError = 'Choose a future date and time for the meeting.');
        return;
      }
    }
    setState(() {
      _timeError = '';
      _saving = true;
    });
    final error = await context.read<PtmCubit>().respondRequest(
          widget.request.id,
          status: _status,
          teacherResponse: _responseCtrl.text,
          meetingStartsAt: _status == 'SCHEDULED' ? _meetingStartsAt : null,
          meetingVenue: _status == 'SCHEDULED' ? _venueCtrl.text : '',
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (error == null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Respond to ${req.studentName}',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '${req.className} · ${req.topic}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(req.message),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Action / Status'),
                items: const [
                  DropdownMenuItem(value: 'SCHEDULED', child: Text('Schedule Meeting')),
                  DropdownMenuItem(value: 'ANSWERED', child: Text('Answer Question / Reply')),
                  DropdownMenuItem(value: 'DECLINED', child: Text('Decline')),
                  DropdownMenuItem(value: 'CLOSED', child: Text('Close')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _status = value);
                },
              ),
              if (_status == 'SCHEDULED') ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await pickPtmDateTime(context, initial: _meetingStartsAt);
                    if (picked != null && mounted) {
                      setState(() {
                        _meetingStartsAt = picked;
                        _timeError = '';
                      });
                    }
                  },
                  icon: const Icon(Icons.event_available_outlined),
                  label: Text(
                    _meetingStartsAt == null
                        ? 'Select Meeting Date & Time'
                        : formatPtmDateTime(_meetingStartsAt!.toIso8601String()),
                  ),
                ),
                if (_timeError.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _timeError,
                      style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _venueCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Venue / Meeting Link',
                    hintText: 'e.g. Staff Room 2 or Google Meet link',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _responseCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Response about student / meeting',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter your response.' : null,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Saving...' : 'Send Response'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Student booking sheet for an existing scheduled PTM invitation.
class PtmBookingSheet extends StatefulWidget {
  const PtmBookingSheet({super.key, required this.invitation});

  final PtmInvitationRecord invitation;

  @override
  State<PtmBookingSheet> createState() => _PtmBookingSheetState();
}

class _PtmBookingSheetState extends State<PtmBookingSheet> {
  final _requestCtrl = TextEditingController();
  String _action = 'CONFIRM';
  List<PtmSlotOption> _slots = const [];
  int? _selectedSlot;
  bool _loadingSlots = true;
  bool _saving = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _requestCtrl.text = widget.invitation.request;
    _loadSlots();
  }

  Future<void> _loadSlots() async {
    try {
      final slots = await context.read<PtmCubit>().loadSlots(widget.invitation.id);
      if (!mounted) return;
      final available = slots.where((s) => s.available).toList();
      setState(() {
        _slots = available;
        _selectedSlot = available.isNotEmpty ? available.first.index : null;
        _loadingSlots = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load available slots.';
        _loadingSlots = false;
      });
    }
  }

  @override
  void dispose() {
    _requestCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (_action == 'CONFIRM' && _selectedSlot == null) return;
    if (_action == 'RESCHEDULE' && _requestCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Enter your preferred time or reason.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    final chosen = _slots.where((s) => s.index == _selectedSlot).firstOrNull;
    final err = await context.read<PtmCubit>().bookInvitation(
          widget.invitation.id,
          action: _action,
          slotIndex: _action == 'CONFIRM' ? chosen?.index : null,
          slotStartsAt: _action == 'CONFIRM' ? chosen?.startsAt : null,
          request: _action == 'RESCHEDULE' ? _requestCtrl.text : '',
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (err == null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.invitation.event.title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _action,
            decoration: const InputDecoration(labelText: 'Response'),
            items: const [
              DropdownMenuItem(value: 'CONFIRM', child: Text('Accept & select a slot')),
              DropdownMenuItem(value: 'RESCHEDULE', child: Text('Request a new time')),
              DropdownMenuItem(value: 'DECLINE', child: Text('Decline invitation')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _action = v);
            },
          ),
          const SizedBox(height: 12),
          if (_action == 'CONFIRM')
            if (_loadingSlots)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_slots.isEmpty)
              const Text('No slots available. You can request a new time.')
            else
              DropdownButtonFormField<int>(
                initialValue: _selectedSlot,
                decoration: const InputDecoration(labelText: 'Available time slot'),
                items: [
                  for (final slot in _slots)
                    DropdownMenuItem(
                      value: slot.index,
                      child: Text(formatPtmDateTime(slot.startsAt)),
                    ),
                ],
                onChanged: (v) => setState(() => _selectedSlot = v),
              ),
          if (_action == 'RESCHEDULE')
            TextFormField(
              controller: _requestCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Preferred time / reason'),
            ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving || (_action == 'CONFIRM' && _selectedSlot == null) ? null : _submit,
            child: Text(_saving ? 'Saving...' : 'Save Response'),
          ),
        ],
      ),
    );
  }
}

/// Teacher sheet to record attendance, meeting discussion, and follow-up.
class TeacherAttendanceSheet extends StatefulWidget {
  const TeacherAttendanceSheet({super.key, required this.invitation});

  final PtmInvitationRecord invitation;

  @override
  State<TeacherAttendanceSheet> createState() => _TeacherAttendanceSheetState();
}

class _TeacherAttendanceSheetState extends State<TeacherAttendanceSheet> {
  late String _attendance = widget.invitation.attendance;
  late final _discussionCtrl = TextEditingController(text: widget.invitation.discussion);
  late final _followUpCtrl = TextEditingController(text: widget.invitation.followUp);
  bool _saving = false;

  @override
  void dispose() {
    _discussionCtrl.dispose();
    _followUpCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);
    final err = await context.read<PtmCubit>().recordAttendance(
          widget.invitation.id,
          attendance: _attendance,
          discussion: _discussionCtrl.text,
          followUp: _followUpCtrl.text,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (err == null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Meeting Record · ${widget.invitation.studentName}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _attendance,
              decoration: const InputDecoration(labelText: 'Guardian Attendance'),
              items: const [
                DropdownMenuItem(value: 'PENDING', child: Text('Pending')),
                DropdownMenuItem(value: 'PRESENT', child: Text('Present')),
                DropdownMenuItem(value: 'ABSENT', child: Text('Absent')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _attendance = v);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _discussionCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Discussion & response about student'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _followUpCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Follow-up action'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Saving...' : 'Save Meeting Record'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Student feedback sheet for a completed meeting or published review.
class StudentFeedbackSheet extends StatefulWidget {
  const StudentFeedbackSheet({
    super.key,
    required this.title,
    required this.initialText,
    required this.initialConcern,
    this.initialSatisfaction,
    this.isReview = false,
    this.initialAcknowledged = false,
    required this.onSubmit,
  });

  final String title;
  final String initialText;
  final String initialConcern;
  final int? initialSatisfaction;
  final bool isReview;
  final bool initialAcknowledged;
  final Future<String?> Function(
    String text,
    String concern,
    int? satisfaction,
    bool acknowledged,
  ) onSubmit;

  @override
  State<StudentFeedbackSheet> createState() => _StudentFeedbackSheetState();
}

class _StudentFeedbackSheetState extends State<StudentFeedbackSheet> {
  late final _textCtrl = TextEditingController(text: widget.initialText);
  late final _concernCtrl = TextEditingController(text: widget.initialConcern);
  late int? _satisfaction = widget.initialSatisfaction;
  late bool _acknowledged = widget.initialAcknowledged;
  bool _saving = false;

  @override
  void dispose() {
    _textCtrl.dispose();
    _concernCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);
    final err = await widget.onSubmit(
      _textCtrl.text,
      _concernCtrl.text,
      _satisfaction,
      _acknowledged,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (err == null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              initialValue: _satisfaction,
              decoration: const InputDecoration(labelText: 'Satisfaction (Optional)'),
              items: const [
                DropdownMenuItem(value: null, child: Text('No rating')),
                DropdownMenuItem(value: 5, child: Text('5 / 5 - Excellent')),
                DropdownMenuItem(value: 4, child: Text('4 / 5 - Good')),
                DropdownMenuItem(value: 3, child: Text('3 / 5 - Average')),
                DropdownMenuItem(value: 2, child: Text('2 / 5 - Needs improvement')),
                DropdownMenuItem(value: 1, child: Text('1 / 5 - Unsatisfied')),
              ],
              onChanged: (v) => setState(() => _satisfaction = v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _textCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Response / Questions'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _concernCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Confidential concern (Management only)',
              ),
            ),
            if (widget.isReview) ...[
              const SizedBox(height: 6),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _acknowledged,
                onChanged: (v) => setState(() => _acknowledged = v == true),
                title: const Text('Acknowledge improvement suggestions'),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Submitting...' : 'Submit'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Teacher sheet to write or update a student review / feedback.
class TeacherReviewSheet extends StatefulWidget {
  const TeacherReviewSheet({
    super.key,
    required this.options,
    this.existing,
    this.invitation,
  });

  final PtmOptionsData options;
  final PtmReviewRecord? existing;
  final PtmInvitationRecord? invitation;

  @override
  State<TeacherReviewSheet> createState() => _TeacherReviewSheetState();
}

class _TeacherReviewSheetState extends State<TeacherReviewSheet> {
  final _formKey = GlobalKey<FormState>();
  late String _locationId = widget.existing?.locationId ??
      widget.invitation?.event.locationId ??
      widget.options.locations.firstOrNull?.id ??
      '';
  String _studentId = '';
  String _subjectId = '';
  int _rating = 3;
  bool _published = true;
  final _scoreCtrl = TextEditingController();
  final _strengthsCtrl = TextEditingController();
  final _weakTopicsCtrl = TextEditingController();
  final _suggestionsCtrl = TextEditingController();
  final _goalCtrl = TextEditingController();
  final _followUpCtrl = TextEditingController();
  final _staffNotesCtrl = TextEditingController();
  List<PtmStudentOption> _students = const [];
  bool _loadingStudents = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _studentId = ex.studentId;
      _subjectId = ex.subjectId ?? '';
      _rating = ex.rating;
      _published = ex.published;
      _scoreCtrl.text = ex.score?.toString() ?? '';
      _strengthsCtrl.text = ex.strengths;
      _weakTopicsCtrl.text = ex.weakTopics;
      _suggestionsCtrl.text = ex.suggestions;
      _goalCtrl.text = ex.goal;
      _followUpCtrl.text = ex.followUp;
      _staffNotesCtrl.text = ex.staffNotes;
    } else if (widget.invitation != null) {
      _studentId = widget.invitation!.studentId;
    } else if (_locationId.isNotEmpty) {
      _fetchStudents();
    }
  }

  Future<void> _fetchStudents() async {
    if (_locationId.isEmpty) return;
    setState(() => _loadingStudents = true);
    try {
      final list = await context.read<PtmCubit>().loadStudents(_locationId);
      if (!mounted) return;
      setState(() {
        _students = list;
        if (_studentId.isEmpty && list.isNotEmpty) _studentId = list.first.id;
        _loadingStudents = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingStudents = false);
    }
  }

  @override
  void dispose() {
    _scoreCtrl.dispose();
    _strengthsCtrl.dispose();
    _weakTopicsCtrl.dispose();
    _suggestionsCtrl.dispose();
    _goalCtrl.dispose();
    _followUpCtrl.dispose();
    _staffNotesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true || _studentId.isEmpty || _saving) return;
    final scoreText = _scoreCtrl.text.trim();
    final score = scoreText.isEmpty ? null : double.tryParse(scoreText);
    setState(() => _saving = true);
    final ex = widget.existing;
    final body = <String, Object?>{
      'studentId': _studentId,
      'locationId': _locationId,
      'subjectId': _subjectId.isEmpty ? null : _subjectId,
      'invitationId': ex?.invitationId ?? widget.invitation?.id,
      'score': score,
      'rating': _rating,
      'scores': ex?.scores.map((s) => s.toJson()).toList() ?? const <Map<String, Object?>>[],
      'performance': ex?.performance ?? '',
      'strengths': _strengthsCtrl.text.trim(),
      'weakTopics': _weakTopicsCtrl.text.trim(),
      'participation': '',
      'homework': '',
      'difficulties': '',
      'suggestions': _suggestionsCtrl.text.trim(),
      'practice': '',
      'goal': _goalCtrl.text.trim(),
      'targetDate': ex?.targetDate.isNotEmpty == true ? ex!.targetDate : null,
      'progress': ex?.progress ?? '',
      'attendanceRemarks': '',
      'behaviour': ex?.behaviour ?? '',
      'discipline': '',
      'communication': '',
      'staffNotes': _staffNotesCtrl.text.trim(),
      'followUp': _followUpCtrl.text.trim(),
      'published': _published,
    };
    final err = await context.read<PtmCubit>().saveReview(id: ex?.id, body: body);
    if (!mounted) return;
    setState(() => _saving = false);
    if (err == null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final lockedStudent = widget.existing != null || widget.invitation != null;
    final lockedName = widget.existing?.studentName ?? widget.invitation?.studentName ?? '';
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing != null ? 'Update Student Review' : 'New Student Review',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              if (lockedStudent)
                InputDecorator(
                  decoration: const InputDecoration(labelText: 'Student'),
                  child: Text(lockedName),
                )
              else ...[
                if (widget.options.locations.length > 1)
                  DropdownButtonFormField<String>(
                    initialValue: _locationId,
                    decoration: const InputDecoration(labelText: 'Location'),
                    items: [
                      for (final loc in widget.options.locations)
                        DropdownMenuItem(value: loc.id, child: Text(loc.name)),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _locationId = v;
                        _studentId = '';
                      });
                      _fetchStudents();
                    },
                  ),
                const SizedBox(height: 10),
                if (_loadingStudents)
                  const LinearProgressIndicator()
                else if (_students.isEmpty)
                  const Text('No students assigned to your classes at this location.')
                else
                  DropdownButtonFormField<String>(
                    initialValue: _studentId,
                    decoration: const InputDecoration(labelText: 'Student'),
                    items: [
                      for (final st in _students)
                        DropdownMenuItem(
                          value: st.id,
                          child: Text('${st.name} (${st.className})', overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _studentId = v ?? ''),
                  ),
              ],
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _subjectId,
                decoration: const InputDecoration(labelText: 'Subject'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('General student review')),
                  for (final sub in widget.options.subjects)
                    DropdownMenuItem(value: sub.id, child: Text(sub.name)),
                ],
                onChanged: widget.existing != null ? null : (v) => setState(() => _subjectId = v ?? ''),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _rating,
                      decoration: const InputDecoration(labelText: 'Rating (1–5)'),
                      items: [
                        for (var i = 1; i <= 5; i++)
                          DropdownMenuItem(value: i, child: Text('$i / 5')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _rating = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _scoreCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Score / 100'),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final n = double.tryParse(v.trim());
                        if (n == null || n < 0 || n > 100) return '0–100 only';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(controller: _strengthsCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Strengths')),
              const SizedBox(height: 8),
              TextFormField(controller: _weakTopicsCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Needs Improvement / Weak Topics')),
              const SizedBox(height: 8),
              TextFormField(controller: _suggestionsCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Suggestions')),
              const SizedBox(height: 8),
              TextFormField(controller: _goalCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Goal')),
              const SizedBox(height: 8),
              TextFormField(controller: _followUpCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Follow-up Note')),
              const SizedBox(height: 8),
              TextFormField(controller: _staffNotesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Private Staff Notes (Hidden from student)')),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _published,
                onChanged: (v) => setState(() => _published = v),
                title: const Text('Publish to student immediately'),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saving || _studentId.isEmpty ? null : _submit,
                child: Text(_saving ? 'Saving...' : (_published ? 'Publish Review' : 'Save Draft')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
