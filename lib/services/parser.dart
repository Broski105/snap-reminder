import '../models/memo.dart';
import 'text_utils.dart';

/// What the parser understood from one sentence, typed or dictated.
class ParsedInput {
  final String title;
  final DateTime? due;
  final bool hasTime;
  final Repeat repeat;

  const ParsedInput({
    required this.title,
    this.due,
    this.hasTime = false,
    this.repeat = Repeat.none,
  });
}

/// Finds dates, times and repetitions in French or English sentences:
/// "examen le 17 feb à 10h", "relire ce livre dans 3 jours",
/// "remind me to call mom tomorrow at 6pm", "boire de l'eau toutes les 2 heures".
class Parser {
  static const _months = <String, int>{
    'janvier': 1, 'janv': 1, 'january': 1, 'jan': 1,
    'fevrier': 2, 'fevr': 2, 'fev': 2, 'february': 2, 'feb': 2,
    'mars': 3, 'march': 3, 'mar': 3,
    'avril': 4, 'avr': 4, 'april': 4, 'apr': 4,
    'mai': 5, 'may': 5,
    'juin': 6, 'june': 6, 'jun': 6,
    'juillet': 7, 'juil': 7, 'july': 7, 'jul': 7,
    'aout': 8, 'august': 8, 'aug': 8,
    'septembre': 9, 'september': 9, 'sept': 9, 'sep': 9,
    'octobre': 10, 'october': 10, 'oct': 10,
    'novembre': 11, 'november': 11, 'nov': 11,
    'decembre': 12, 'december': 12, 'dec': 12,
  };

  static const _weekdays = <String, int>{
    'lundi': 1, 'monday': 1, 'mardi': 2, 'tuesday': 2,
    'mercredi': 3, 'wednesday': 3, 'jeudi': 4, 'thursday': 4,
    'vendredi': 5, 'friday': 5, 'samedi': 6, 'saturday': 6,
    'dimanche': 7, 'sunday': 7,
  };

  static const _numberWords = <String, int>{
    'un': 1, 'une': 1, 'a': 1, 'an': 1, 'one': 1,
    'deux': 2, 'two': 2, 'trois': 3, 'three': 3, 'quatre': 4, 'four': 4,
    'cinq': 5, 'five': 5, 'six': 6, 'dix': 10, 'ten': 10,
    'quinze': 15, 'fifteen': 15, 'vingt': 20, 'twenty': 20,
    'trente': 30, 'thirty': 30,
  };

  static final _monthAlt = (_months.keys.toList()
        ..sort((a, b) => b.length.compareTo(a.length)))
      .join('|');
  static final _weekdayAlt = _weekdays.keys.join('|');
  static final _numAlt = '\\d+|${_numberWords.keys.join('|')}';

  static const _unitMinutes = r'minutes?|mins?|mn';
  static const _unitHours = r'heures?|hours?|hrs?|h';
  static const _unitDays = r'jours?|days?';
  static const _unitWeeks = r'semaines?|weeks?';
  static const _unitMonths = r'mois|months?';

  static int? _num(String s) => int.tryParse(s) ?? _numberWords[s];

  static ParsedInput parse(String input, DateTime now) {
    final folded = foldSameLength(input);
    final removed = List<bool>.filled(input.length, false);

    RegExpMatch? take(RegExp re) {
      for (final m in re.allMatches(folded)) {
        var free = true;
        for (var i = m.start; i < m.end; i++) {
          if (removed[i]) {
            free = false;
            break;
          }
        }
        if (!free) continue;
        for (var i = m.start; i < m.end; i++) {
          removed[i] = true;
        }
        return m;
      }
      return null;
    }

    DateTime? day;
    int? hour;
    int? minute;
    DateTime? exact;
    var repeat = Repeat.none;

    // 1. Repetition: "toutes les 2 heures", "every day", "chaque semaine".
    final rep = take(RegExp(
        '\\b(?:toutes les|tous les|every|chaque|each)\\s+(?:($_numAlt)\\s*)?'
        '($_unitMinutes|heures?|hours?|$_unitDays|$_unitWeeks|$_unitMonths|minute|heure|hour|jour|day|semaine|week|month)\\b'));
    if (rep != null) {
      final n = rep.group(1) == null ? 1 : (_num(rep.group(1)!) ?? 1);
      final u = rep.group(2)!;
      if (RegExp('^($_unitMinutes|minute)\$').hasMatch(u)) {
        repeat = Repeat(RepeatKind.minutes, every: n);
      } else if (RegExp(r'^(heures?|hours?|heure|hour)$').hasMatch(u)) {
        repeat = Repeat(RepeatKind.hours, every: n);
      } else if (RegExp('^($_unitDays|jour|day)\$').hasMatch(u)) {
        repeat = n == 1
            ? const Repeat(RepeatKind.daily)
            : Repeat(RepeatKind.hours, every: 24 * n);
      } else if (RegExp('^($_unitWeeks|semaine|week)\$').hasMatch(u)) {
        repeat = const Repeat(RepeatKind.weekly);
      } else {
        repeat = const Repeat(RepeatKind.monthly);
      }
    } else {
      final word = take(RegExp(
          r'\b(daily|hourly|weekly|monthly|quotidiennement|tous les jours)\b'));
      if (word != null) {
        repeat = switch (word.group(1)) {
          'hourly' => const Repeat(RepeatKind.hours),
          'weekly' => const Repeat(RepeatKind.weekly),
          'monthly' => const Repeat(RepeatKind.monthly),
          _ => const Repeat(RepeatKind.daily),
        };
      }
    }

    // 2. Relative: "dans 3 jours", "in 20 minutes", "dans 2h".
    final rel = take(RegExp(
        '\\b(?:dans|in)\\s+($_numAlt)\\s*($_unitMinutes|$_unitHours|$_unitDays|$_unitWeeks|$_unitMonths)\\b'));
    if (rel != null) {
      final n = _num(rel.group(1)!) ?? 1;
      final u = rel.group(2)!;
      if (RegExp('^($_unitMinutes)\$').hasMatch(u)) {
        exact = now.add(Duration(minutes: n));
      } else if (RegExp('^($_unitHours)\$').hasMatch(u)) {
        exact = now.add(Duration(hours: n));
      } else if (RegExp('^($_unitDays)\$').hasMatch(u)) {
        day = DateTime(now.year, now.month, now.day + n);
      } else if (RegExp('^($_unitWeeks)\$').hasMatch(u)) {
        day = DateTime(now.year, now.month, now.day + 7 * n);
      } else {
        day = DateTime(now.year, now.month + n, now.day);
      }
    }

    // 3. Day words.
    if (day == null && exact == null) {
      final dw = take(RegExp(
          r"\b(apres-demain|apres demain|the day after tomorrow|day after tomorrow|demain|tomorrow|aujourd'hui|aujourd hui|today|ce soir|tonight)\b"));
      if (dw != null) {
        final w = dw.group(1)!;
        if (w.contains('apres') || w.contains('after')) {
          day = DateTime(now.year, now.month, now.day + 2);
        } else if (w == 'demain' || w == 'tomorrow') {
          day = DateTime(now.year, now.month, now.day + 1);
        } else {
          day = DateTime(now.year, now.month, now.day);
          if (w == 'ce soir' || w == 'tonight') hour = 20;
        }
      }
    }

    // 4. Absolute date: "le 17 février", "17 feb 2027", "feb 17", "17/02".
    if (day == null && exact == null) {
      final dm = take(RegExp(
          '\\b(?:le |on |the )?(\\d{1,2})(?:er|st|nd|rd|th)?\\s+($_monthAlt)\\.?(?:\\s+(\\d{4}))?\\b'));
      final md = dm == null
          ? take(RegExp(
              '\\b(?:on )?($_monthAlt)\\.?\\s+(\\d{1,2})(?:st|nd|rd|th)?(?:,?\\s+(\\d{4}))?\\b'))
          : null;
      final numeric = (dm == null && md == null)
          ? take(RegExp(r'\b(?:le |on )?(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b'))
          : null;
      int? d, mo, y;
      if (dm != null) {
        d = int.parse(dm.group(1)!);
        mo = _months[dm.group(2)!];
        y = dm.group(3) == null ? null : int.parse(dm.group(3)!);
      } else if (md != null) {
        mo = _months[md.group(1)!];
        d = int.parse(md.group(2)!);
        y = md.group(3) == null ? null : int.parse(md.group(3)!);
      } else if (numeric != null) {
        d = int.parse(numeric.group(1)!);
        mo = int.parse(numeric.group(2)!);
        final ys = numeric.group(3);
        y = ys == null ? null : (ys.length == 2 ? 2000 + int.parse(ys) : int.parse(ys));
      }
      if (d != null && mo != null && mo >= 1 && mo <= 12 && d >= 1 && d <= 31) {
        var candidate = DateTime(y ?? now.year, mo, d);
        if (y == null && candidate.isBefore(DateTime(now.year, now.month, now.day))) {
          candidate = DateTime(now.year + 1, mo, d);
        }
        day = candidate;
      }
    }

    // 5. Weekday: "lundi", "next friday", "vendredi prochain".
    if (day == null && exact == null) {
      final wd = take(RegExp(
          '\\b(?:next |ce |on )?($_weekdayAlt)(?: prochain| next)?\\b'));
      if (wd != null) {
        final target = _weekdays[wd.group(1)!]!;
        var delta = (target - now.weekday) % 7;
        if (delta == 0) delta = 7;
        day = DateTime(now.year, now.month, now.day + delta);
      }
    }

    // 6. Time: "à 10h", "10h30", "22:00", "10 am", "6pm", "midi".
    if (exact == null) {
      final ampm = take(RegExp(
          r'\b(?:a |at |vers |@ ?)?(\d{1,2})(?::(\d{2}))?\s*(am|pm|du matin|du soir|de l.apres-midi)\b'));
      if (ampm != null) {
        var h = int.parse(ampm.group(1)!);
        final suffix = ampm.group(3)!;
        final pm = suffix == 'pm' || suffix.contains('soir') || suffix.contains('apres');
        if (pm && h < 12) h += 12;
        if (!pm && h == 12) h = 0;
        hour = h;
        minute = ampm.group(2) == null ? 0 : int.parse(ampm.group(2)!);
      } else {
        final t = take(RegExp(
            r'\b(?:a |at |vers |@ ?)?([01]?\d|2[0-3])\s*(?:h|:|heures?)\s*([0-5]\d)?\b'));
        if (t != null) {
          hour = int.parse(t.group(1)!);
          minute = t.group(2) == null ? 0 : int.parse(t.group(2)!);
        } else {
          final named = take(RegExp(r'\b(?:a |at )?(midi|noon|minuit|midnight)\b'));
          if (named != null) {
            final w = named.group(1)!;
            hour = (w == 'midi' || w == 'noon') ? 12 : 0;
            minute = 0;
          }
        }
      }
    }

    // Combine.
    DateTime? due;
    var hasTime = false;
    if (exact != null) {
      due = DateTime(exact.year, exact.month, exact.day, exact.hour, exact.minute);
      hasTime = true;
    } else if (day != null) {
      hasTime = hour != null;
      due = DateTime(day.year, day.month, day.day, hour ?? 9, minute ?? 0);
    } else if (hour != null) {
      hasTime = true;
      due = DateTime(now.year, now.month, now.day, hour, minute ?? 0);
      if (!due.isAfter(now)) due = due.add(const Duration(days: 1));
    } else if (!repeat.isNone) {
      due = DateTime(now.year, now.month, now.day, now.hour, now.minute)
          .add(const Duration(minutes: 1));
      hasTime = true;
    }

    return ParsedInput(
      title: _cleanTitle(input, removed),
      due: due,
      hasTime: hasTime,
      repeat: repeat,
    );
  }

  static final _leading = RegExp(
      r"^(?:(?:j'ai|j ai|je dois|il faut|rappelle[- ]moi(?: de| d')?|n'oublie pas(?: de| d')?|i have|i've got|i must|i need to|remind me(?: to)?|don't forget(?: to)?)\s+)+(?:(?:un|une|a|an)\s+)?",
      caseSensitive: false);
  static final _trailing = RegExp(
      r"(?:\s+(?:le|la|les|a|à|at|on|the|pour|for|de|du|et|and|vers|,|-))+\s*$",
      caseSensitive: false);

  static String _cleanTitle(String input, List<bool> removed) {
    final b = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      b.write(removed[i] ? ' ' : input[i]);
    }
    var t = b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    t = t.replaceAll(RegExp(r'^[,.\-:;]+|[,.\-:;]+$'), '').trim();
    String prev;
    do {
      prev = t;
      t = t.replaceFirst(_leading, '').replaceFirst(_trailing, '').trim();
    } while (t != prev && t.isNotEmpty);
    if (t.isEmpty) return '';
    return t[0].toUpperCase() + t.substring(1);
  }
}
