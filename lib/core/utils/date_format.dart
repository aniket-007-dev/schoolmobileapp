/// Shared date labels, so every screen shows dates the same way (no `intl` dependency).
const _shortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// `3` -> `Mar`. Returns an empty string for a month outside 1-12.
String shortMonthName(int month) =>
    month >= 1 && month <= 12 ? _shortMonths[month - 1] : '';

/// ISO date or date-time -> `05 Mar 2026`. Empty input shows a dash; unparsable input is
/// returned unchanged.
String formatDisplayDate(String iso) {
  if (iso.trim().isEmpty) return '—';
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  final local = parsed.toLocal();
  return '${local.day.toString().padLeft(2, '0')} ${shortMonthName(local.month)} ${local.year}';
}

/// Month key `2026-07` -> `Jul 26`, used as a chart axis label.
String formatMonthKey(String key) {
  final parts = key.split('-');
  if (parts.length < 2) return key;
  final year = parts[0];
  final month = int.tryParse(parts[1]) ?? 0;
  final name = shortMonthName(month);
  if (name.isEmpty) return key;
  return year.length == 4 ? '$name ${year.substring(2)}' : name;
}
