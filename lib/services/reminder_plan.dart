import '../models/memo.dart';

/// One notification to show at [at].
class PlannedReminder {
  final DateTime at;
  final Memo? memo;

  /// Minutes before the due time (0 = on time). Unused for the daily quote.
  final int offset;
  final String? quote;

  const PlannedReminder(this.at, {this.memo, this.offset = 0, this.quote});
}

/// Builds the list of upcoming notifications. Phones cap how many can be
/// waiting (iOS keeps 64), so only the nearest [limit] are kept; the plan is
/// rebuilt every time the app opens or a memo changes.
class ReminderPlan {
  static List<PlannedReminder> build({
    required Iterable<Memo> memos,
    required DateTime now,
    String? quoteText,
    int quoteHour = 8,
    int limit = 60,
    Duration horizon = const Duration(days: 60),
  }) {
    final out = <PlannedReminder>[];
    final end = now.add(horizon);

    for (final m in memos) {
      if (m.deleted || m.done) continue;
      var occ = m.dueMinute;
      var count = 0;
      while (!occ.isAfter(end) && count < 40) {
        final until = m.repeat.until;
        if (until != null && occ.isAfter(until)) break;
        for (final off in m.remindBefore) {
          final at = occ.subtract(Duration(minutes: off));
          if (at.isAfter(now)) out.add(PlannedReminder(at, memo: m, offset: off));
        }
        if (m.repeat.isNone) break;
        occ = m.repeat.next(occ);
        count++;
      }
    }

    if (quoteText != null && quoteText.isNotEmpty) {
      for (var d = 0; d < 7; d++) {
        final at = DateTime(now.year, now.month, now.day + d, quoteHour);
        if (at.isAfter(now)) out.add(PlannedReminder(at, quote: quoteText));
      }
    }

    out.sort((a, b) => a.at.compareTo(b.at));
    return out.length > limit ? out.sublist(0, limit) : out;
  }
}
