import 'package:flutter_test/flutter_test.dart';
import 'package:snap_reminder/l10n/strings.dart';

void main() {
  test('interface texts exist in both languages', () {
    expect(const S('fr').t('save'), 'Enregistrer');
    expect(const S('en').t('save'), 'Save');
  });
}
