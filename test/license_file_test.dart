import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('project ships the full GNU GPL v3.0 license text', () {
    for (final name in <String>['LICENSE', 'LICENCE']) {
      final file = File(name);
      expect(file.existsSync(), isTrue, reason: '$name should exist');

      final text = file.readAsStringSync();
      expect(text, contains('GNU GENERAL PUBLIC LICENSE'));
      expect(text, contains('Version 3, 29 June 2007'));
      expect(text, contains('TERMS AND CONDITIONS'));
      expect(text, contains('END OF TERMS AND CONDITIONS'));
      expect(text, contains('How to Apply These Terms to Your New Programs'));
    }
  });
}
