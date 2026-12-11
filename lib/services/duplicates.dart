import '../models/memo.dart';
import 'text_utils.dart';

/// Result of checking a new memo against the user's existing ones.
class DuplicateResult {
  /// Same subject at the same date and minute: saving is refused.
  final Memo? blockedBy;

  /// Very similar subject at the same date and minute: ask the user.
  final Memo? similarTo;

  const DuplicateResult({this.blockedBy, this.similarTo});

  bool get isClear => blockedBy == null && similarTo == null;
}

class Duplicates {
  static const _stopWords = {
    'le', 'la', 'les', 'l', 'un', 'une', 'des', 'de', 'du', 'd', 'mon', 'ma',
    'mes', 'ton', 'ta', 'tes', 'son', 'sa', 'ses', 'ce', 'cet', 'cette',
    'the', 'a', 'an', 'my', 'your', 'his', 'her', 'to', 'of', 'for', 'pour',
  };

  /// French and English words that name the same thing.
  static const _synonyms = {
    'examen': 'exam', 'exams': 'exam', 'examens': 'exam', 'examination': 'exam',
    'test': 'exam', 'partiel': 'exam', 'partiels': 'exam',
    'rdv': 'appointment', 'rendezvous': 'appointment',
    'reunion': 'meeting', 'meetings': 'meeting',
    'medecin': 'doctor', 'docteur': 'doctor', 'doc': 'doctor',
    'anniversaire': 'birthday', 'anniv': 'birthday',
    'poulet': 'chicken', 'livre': 'book', 'bouquin': 'book',
    'facture': 'bill', 'factures': 'bill', 'bills': 'bill',
    'cours': 'class', 'classe': 'class', 'lecon': 'lesson',
    'devoir': 'homework', 'devoirs': 'homework',
    'appeler': 'call', 'appel': 'call',
  };

  /// Cleaned subject: lowercase, no accents, no small words, synonyms merged.
  static String subjectKey(String title) {
    final folded = fold(title).replaceAll('rendez vous', 'rendezvous');
    final words = folded
        .split(' ')
        .where((w) => w.isNotEmpty && !_stopWords.contains(w))
        .map((w) => _synonyms[w] ?? w)
        .toList();
    return words.join(' ');
  }

  /// Checks [candidate] against [existing]. Only memos of the same user are
  /// passed in, so another user's identical memo never clashes.
  static DuplicateResult check(Memo candidate, Iterable<Memo> existing) {
    final key = subjectKey(candidate.title);
    if (key.isEmpty) return const DuplicateResult();
    Memo? similar;
    for (final m in existing) {
      if (m.id == candidate.id || m.deleted || m.done) continue;
      if (m.dueMinute != candidate.dueMinute) continue;
      final other = subjectKey(m.title);
      if (other == key) return DuplicateResult(blockedBy: m);
      if (similar == null && similarity(other, key) >= 0.8) similar = m;
    }
    return DuplicateResult(similarTo: similar);
  }
}
