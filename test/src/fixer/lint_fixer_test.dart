// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'dart:io';

import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_lint/fixer.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../support/final_locals.dart';

const String _pubspec = '''
name: sample
environment:
  sdk: ">=3.13.0 <4.0.0"
''';
const String _analysisOptions = '''
linter:
  rules:
    - prefer_const_constructors
    - prefer_const_declarations
    - prefer_const_literals_to_create_immutables
    - unnecessary_const
''';
const String _finalLocals = '''
linter:
  rules:
    - prefer_final_locals
''';
const String _point = '''
class Point {
  final int x;

  const Point(this.x);
}

class Segment {
  final Point start;
  final Point end;

  const Segment(this.start, this.end);
}
''';

Directory _package(Map<String, String> files) {
  final directory = Directory(Directory.systemTemp.createTempSync('lint_fixer_').resolveSymbolicLinksSync());
  final all = <String, String>{
    'pubspec.yaml': _pubspec,
    'analysis_options.yaml': _analysisOptions,
    'lib/point.dart': _point,
    ...files,
  };
  for (final entry in all.entries) {
    File(p.join(directory.path, entry.key))
      ..createSync(recursive: true)
      ..writeAsStringSync(entry.value);
  }
  Process.runSync(Platform.resolvedExecutable, <String>['pub', 'get', '--offline'], workingDirectory: directory.path);
  return directory;
}

String _read({required Directory directory, required String path}) =>
    File(p.join(directory.path, path)).readAsStringSync();

List<String> _codes(FixReport report) => <String>{for (final fix in report.fixes) fix.code}.toList();

void main() {
  late Directory directory;

  tearDown(() => directory.deleteSync(recursive: true));

  test('every missing const is added', () async {
    // Arrange
    directory = _package(<String, String>{
      'lib/main.dart': '''
import 'point.dart';

int length() {
  final point = Point(1);
  return point.x;
}
''',
    });

    // Act
    final report = await LintFixer(directory: directory, lints: const <Lint>[]).fix();

    // Assert
    expect(_read(directory: directory, path: 'lib/main.dart'), '''
import 'point.dart';

int length() {
  const point = Point(1);
  return point.x;
}
''');
    expect(report.files, <String>[p.join(directory.path, 'lib/main.dart')]);
    expect(_codes(report), <String>['prefer_const_constructors']);
    expect(report.fixes, hasLength(1));
  });

  test('a const that makes another one possible adds it too', () async {
    // Arrange
    directory = _package(<String, String>{
      'lib/main.dart': '''
import 'point.dart';

final origin = 0;
final segment = Segment(Point(origin), Point(1));
const List<Point> points = <Point>[const Point(2)];
''',
    });

    // Act
    final report = await LintFixer(directory: directory, lints: const <Lint>[]).fix();

    // Assert
    expect(_read(directory: directory, path: 'lib/main.dart'), '''
import 'point.dart';

const origin = 0;
const segment = Segment(Point(origin), Point(1));
const List<Point> points = <Point>[Point(2)];
''');
    expect(
      _codes(report),
      unorderedEquals(<String>['prefer_const_declarations', 'prefer_const_constructors', 'unnecessary_const']),
    );
  });

  test('a target with nothing to fix leaves the package alone', () async {
    // Arrange
    const missingConst = '''
import 'point.dart';

final Point origin = Point(0);
''';
    directory = _package(<String, String>{
      'lib/main.dart': missingConst,
      'lib/clean.dart': '''
import 'point.dart';

const Point origin = Point(0);
''',
    });

    // Act
    final report = await LintFixer(directory: directory, lints: const <Lint>[]).fix(<String>['lib/clean.dart']);

    // Assert
    expect(report.fixes, isEmpty);
    expect(_read(directory: directory, path: 'lib/main.dart'), missingConst);
  });
  test('the quick fixes of a rule are applied to what dart analyze reports', () async {
    // Arrange
    directory = _package(<String, String>{
      'analysis_options.yaml': _finalLocals,
      'lib/main.dart': '''
int twice(int value) {
  var result = value * 2;
  var other = result;
  return other;
}
''',
    });
    final lints = <Lint>[
      Lint(rule: FinalLocals(), fixes: <FixFactory>[WriteNothing.new, MakeFinal.new]),
    ];

    // Act
    final report = await LintFixer(directory: directory, lints: lints).fix();

    // Assert
    expect(_read(directory: directory, path: 'lib/main.dart'), '''
int twice(int value) {
  final result = value * 2;
  final other = result;
  return other;
}
''');
    expect(_codes(report), <String>['prefer_final_locals']);
    expect(report.fixes, hasLength(2));
  });

  test('fixes that each add a member at the end of the same class are all applied at once', () async {
    // Arrange
    final names = <String>[for (var index = 0; index < 12; index++) 'value$index'];
    directory = _package(<String, String>{
      'analysis_options.yaml': _finalLocals,
      'lib/main.dart':
          'class Box {\n'
          '  int sum() {\n'
          '${names.map((name) => '    var $name = 1;\n').join()}'
          '    return ${names.join(' + ')};\n'
          '  }\n'
          '}\n',
    });
    final lints = <Lint>[
      Lint(rule: FinalLocals(), fixes: <FixFactory>[MakeFinalWithHelper.new]),
    ];

    // Act
    final report = await LintFixer(directory: directory, lints: lints).fix();

    // Assert
    final fixed = _read(directory: directory, path: 'lib/main.dart');
    expect(report.fixes, hasLength(12));
    expect(fixed, isNot(contains('var ')));
    expect(fixed, endsWith('${names.map((name) => '\n  void ${name}Helper() {}\n').join()}}\n'));
  });

  test('a rule whose fixes write nothing leaves the package alone', () async {
    // Arrange
    const code = '''
int twice(int value) {
  var result = value * 2;
  return result;
}
''';
    directory = _package(<String, String>{'analysis_options.yaml': _finalLocals, 'lib/main.dart': code});
    final lints = <Lint>[
      Lint(rule: FinalLocals(), fixes: <FixFactory>[WriteNothing.new]),
    ];

    // Act
    final report = await LintFixer(directory: directory, lints: lints).fix();

    // Assert
    expect(report.fixes, isEmpty);
    expect(_read(directory: directory, path: 'lib/main.dart'), code);
  });

  test('a target that does not exist is refused', () async {
    // Arrange
    directory = _package(const <String, String>{});
    final fixer = LintFixer(directory: directory, lints: const <Lint>[]);

    // Act
    final fixing = fixer.fix(<String>['lib/missing.dart']);

    // Assert
    await expectLater(
      fixing,
      throwsA(
        isA<CommonLintsException>().having((exception) => exception.code, 'code', CommonLintsErrorCode.targetNotFound),
      ),
    );
  });
}
