import 'package:flutter_test/flutter_test.dart';
import 'package:snap_reminder/models/memo.dart';
import 'package:snap_reminder/services/duplicates.dart';

Memo memo(String id, String title, DateTime due) => Memo(id: id, title: title, due: due);

void main() {
  final tenAm = DateTime(2027, 2, 17, 10, 0);
  final existing = [memo('a', 'Exam', tenAm)];

  test('same subject, same date and time: blocked', () {
    final r = Duplicates.check(memo('b', 'Exam', tenAm), existing);
    expect(r.blockedBy?.id, 'a');
  });

  test('French synonym is the same subject', () {
    final r = Duplicates.check(memo('b', "L'examen", tenAm), existing);
    expect(r.blockedBy?.id, 'a');
  });

  test('same subject, another hour: allowed', () {
    expect(Duplicates.check(memo('b', 'Exam', DateTime(2027, 2, 17, 22, 0)), existing).isClear, true);
    expect(Duplicates.check(memo('c', 'Exam', DateTime(2027, 2, 17, 9, 0)), existing).isClear, true);
  });

  test('another subject at the same time: allowed', () {
    expect(Duplicates.check(memo('b', 'School appointment', tenAm), existing).blockedBy, isNull);
  });
}
