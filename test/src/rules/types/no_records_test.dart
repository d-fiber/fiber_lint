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

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
// ignore: implementation_imports
import 'package:analyzer_testing/src/analysis_rule/pub_package_resolution.dart' show ExpectedDiagnostic;
import 'package:fiber_lint/src/rules/types/no_records.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoRecordsTest);
  });
}

@reflectiveTest
final class NoRecordsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoRecords();
    newPackage('pairs').addFile('lib/pairs.dart', _pairs);
    super.setUp();
  }

  static const String _pairs = '''
typedef Point = (int, int);

(int, int) origin() => (0, 0);

extension NumberedExtension<E> on Iterable<E> {
  Iterable<(int, E)> get numbered => const [];
}
''';

  ExpectedDiagnostic _at({required String code, required String text, bool isLast = false}) =>
      lint(isLast ? code.lastIndexOf(text) : code.indexOf(text), text.length);

  Future<void> test_recordTypes() async {
    // Arrange
    const code = '''
typedef Pair = (int, int);

final class Tasks {
  final ({int count, String name})? last = null;

  List<(int, String)> all((int, int) range) => const [];
}
''';

    // Assert
    await assertDiagnostics(code, [
      _at(code: code, text: '(int, int);'.substring(0, 10)),
      _at(code: code, text: '({int count, String name})?'),
      _at(code: code, text: '(int, String)'),
      _at(code: code, text: '(int, int) range'.substring(0, 10), isLast: true),
    ]);
  }

  Future<void> test_nestedRecordReportedOnce() async {
    // Arrange
    const code = '''
((int, int), String) nested() => ((1, 2), 'a');
''';

    // Assert
    await assertDiagnostics(code, [
      _at(code: code, text: '((int, int), String)'),
      _at(code: code, text: "((1, 2), 'a')"),
    ]);
  }

  Future<void> test_literalsAndPatterns() async {
    // Arrange
    const code = '''
Object pair() => (1, 'a');

Object named() => (count: 1);

int sum(Object value) {
  final (int a, int b) = value as dynamic;
  return switch (value) {
    (final int x, final int y) => x + y + a + b,
    _ => 0,
  };
}
''';

    // Assert
    await assertDiagnostics(code, [
      _at(code: code, text: "(1, 'a')"),
      _at(code: code, text: '(count: 1)'),
      _at(code: code, text: '(int a, int b)'),
      _at(code: code, text: '(final int x, final int y)'),
    ]);
  }

  Future<void> test_useOfAnotherPackage() async {
    // Arrange
    const code = r'''
import 'package:pairs/pairs.dart';

int first(List<String> names) {
  for (final entry in names.numbered) {
    return entry.$1;
  }
  final Point point = origin();
  return names.numbered.first.$1 + names.map((name) => name.length).length + point.$1;
}
''';

    // Assert
    await assertDiagnostics(code, [
      _at(code: code, text: 'names.numbered'),
      _at(code: code, text: 'Point'),
      _at(code: code, text: 'origin()'),
      _at(code: code, text: 'names.numbered', isLast: true),
    ]);
  }

  Future<void> test_ownDeclarationReportedOnce() async {
    // Arrange
    const code = r'''
(int, int) pair() => (1, 2);

int first() => pair().$1;
''';

    // Assert
    await assertDiagnostics(code, [_at(code: code, text: '(int, int)'), _at(code: code, text: '(1, 2)')]);
  }

  Future<void> test_noRecord() async {
    // Arrange
    const code = '''
final class TaskSummary {
  final int id;
  final String title;

  const TaskSummary({required this.id, required this.title});
}

TaskSummary firstTask() => const TaskSummary(id: 1, title: 'Write the plan');

int length(List<String> names) => (names.length + 1) * 2;
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_generatedFile() async {
    // Arrange
    final generated = newFile('$testPackageLibPath/tasks.g.dart', '(int, int) pair() => (1, 2);\n');

    // Assert
    await assertNoDiagnosticsInFile(generated.path);
  }
}
