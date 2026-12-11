import 'package:flutter_test/flutter_test.dart';
import 'package:snap_reminder/models/memo.dart';
import 'package:snap_reminder/services/parser.dart';

void main() {
  // Friday 11 December 2026, 21:00.
  final now = DateTime(2026, 12, 11, 21, 0);

  test('French date and time', () {
    final p = Parser.parse("j'ai un examen le 17 février à 10h", now);
    expect(p.title, 'Examen');
    expect(p.due, DateTime(2027, 2, 17, 10, 0));
    expect(p.hasTime, true);
  });

  test('English month first, pm', () {
    final p = Parser.parse('exam feb 17 at 10pm', now);
    expect(p.title, 'Exam');
    expect(p.due, DateTime(2027, 2, 17, 22, 0));
  });

  test('relative days', () {
    final p = Parser.parse('je dois relire ce livre dans 3 jours', now);
    expect(p.title, 'Relire ce livre');
    expect(p.due, DateTime(2026, 12, 14, 9, 0));
  });

  test('relative minutes', () {
    final p = Parser.parse('call mom in 20 minutes', now);
    expect(p.title, 'Call mom');
    expect(p.due, DateTime(2026, 12, 11, 21, 20));
  });

  test('tomorrow with minutes', () {
    final p = Parser.parse('demain 9h30 dentiste', now);
    expect(p.title, 'Dentiste');
    expect(p.due, DateTime(2026, 12, 12, 9, 30));
  });

  test('repeat every 2 hours', () {
    final p = Parser.parse("boire de l'eau toutes les 2 heures", now);
    expect(p.title, "Boire de l'eau");
    expect(p.repeat, const Repeat(RepeatKind.hours, every: 2));
  });

  test('time only, already past today, goes to tomorrow', () {
    final p = Parser.parse('pills at 8am', now);
    expect(p.due, DateTime(2026, 12, 12, 8, 0));
  });
}
