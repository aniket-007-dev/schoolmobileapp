typedef Json = Map<String, dynamic>;

String? _toIstIfUtc(String? value, String? timeZone) {
  if (value == null || timeZone != 'UTC') return value;
  final match = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(value);
  if (match == null) return value;
  final hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2)!);
  if (hour > 23 || minute > 59) return value;
  final total = (hour * 60 + minute + 330) % 1440;
  final h = (total ~/ 60).toString().padLeft(2, '0');
  final m = (total % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

class AttendanceDay {
  AttendanceDay(Json data, {String? timeZone})
    : date = data['date'] as String,
      status = data['status'] as String,
      holiday = data['holiday'] as String?,
      halfOff = data['weekOff'] == 'half',
      sessions = (data['sessions'] as List)
          .cast<Json>()
          .map(
            (s) => {
              ...s,
              'in': _toIstIfUtc(s['in'] as String?, timeZone),
              'out': _toIstIfUtc(s['out'] as String?, timeZone),
            },
          )
          .toList();
  final String date, status;
  final String? holiday;
  final bool halfOff;
  final List<Json> sessions;
  String? get openId => sessions.isEmpty || sessions.last['out'] != null
      ? null
      : sessions.last['id'] as String;
  int get minutes =>
      sessions.fold<int>(0, (sum, s) => sum + (s['minutes'] as int));
}

class Attendance {
  Attendance(Json data)
    : today = data['today'] as String,
      month = data['month'] as String,
      timeZone = data['timeZone'] as String?,
      enabled = data['enabled'] == true,
      shift = data['shift'] as Json,
      radius = data['radius'] as int?,
      days = (data['days'] as List)
          .cast<Json>()
          .map((d) => AttendanceDay(d, timeZone: data['timeZone'] as String?))
          .toList();
  final String today, month;
  final String? timeZone;
  final Json shift;
  final int? radius;
  final bool enabled;
  final List<AttendanceDay> days;
  AttendanceDay get current => days.firstWhere((d) => d.date == today);
}
