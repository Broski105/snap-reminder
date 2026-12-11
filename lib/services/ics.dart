import '../models/memo.dart';

/// Builds an .ics calendar event with alarms, so the phone's Calendar app
/// can ring for a memo even when the web app is closed and offline.
class Ics {
  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _utc(DateTime d) {
    final u = d.toUtc();
    return '${u.year}${_two(u.month)}${_two(u.day)}T${_two(u.hour)}${_two(u.minute)}00Z';
  }

  static String _escape(String s) => s
      .replaceAll('\\', '\\\\')
      .replaceAll(';', '\\;')
      .replaceAll(',', '\\,')
      .replaceAll('\n', '\\n');

  static String? _rrule(Repeat r) {
    final until = r.until == null ? '' : ';UNTIL=${_utc(r.until!)}';
    switch (r.kind) {
      case RepeatKind.none:
        return null;
      case RepeatKind.minutes:
        return 'RRULE:FREQ=MINUTELY;INTERVAL=${r.every}$until';
      case RepeatKind.hours:
        return 'RRULE:FREQ=HOURLY;INTERVAL=${r.every}$until';
      case RepeatKind.daily:
        return 'RRULE:FREQ=DAILY$until';
      case RepeatKind.weekly:
        return 'RRULE:FREQ=WEEKLY$until';
      case RepeatKind.monthly:
        return 'RRULE:FREQ=MONTHLY$until';
    }
  }

  static String event(Memo m) {
    final lines = <String>[
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Snap Reminder//EN',
      'BEGIN:VEVENT',
      'UID:${m.id}@snapreminder',
      'DTSTAMP:${_utc(DateTime.now())}',
      'DTSTART:${_utc(m.dueMinute)}',
      'DTEND:${_utc(m.dueMinute.add(const Duration(minutes: 15)))}',
      'SUMMARY:${_escape(m.title)}',
    ];
    final rule = _rrule(m.repeat);
    if (rule != null) lines.add(rule);
    for (final off in m.remindBefore) {
      lines.addAll([
        'BEGIN:VALARM',
        'ACTION:DISPLAY',
        'DESCRIPTION:${_escape(m.title)}',
        'TRIGGER:-PT${off}M',
        'END:VALARM',
      ]);
    }
    lines.addAll(['END:VEVENT', 'END:VCALENDAR']);
    return lines.join('\r\n');
  }
}
