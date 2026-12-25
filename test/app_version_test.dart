import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:neetora/config.dart';

void main() {
  test('the version on the Profile screen is the one in pubspec.yaml', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    final name = line.substring('version:'.length).trim().split('+').first;
    expect(appVersion, name);
  });
}
