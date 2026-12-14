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
// `ExpectedDiagnostic` is not exported by the public library.
// ignore: implementation_imports
import 'package:analyzer_testing/src/analysis_rule/pub_package_resolution.dart' show ExpectedDiagnostic;
import 'package:fiber_lint/src/fixes/comments/remove_fiber_ignore.dart';
import 'package:fiber_lint/src/rules/comments/no_fiber_ignore.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoFiberIgnoreTest);
  });
}

@reflectiveTest
final class NoFiberIgnoreTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoFiberIgnore();
    super.setUp();
  }

  Future<void> test_lineAndFileIgnores() async {
    // Arrange
    const code = '''
// ignore_for_file: fiber_services_lints/use_log

// ignore: fiber_app_lints/named_parameters_from_two
int add(int first, int second) => first + second;
''';

    // Assert
    await assertDiagnostics(code, [
      _code(code: code, text: 'fiber_services_lints/use_log'),
      _code(code: code, text: 'fiber_app_lints/named_parameters_from_two'),
    ]);
  }

  Future<void> test_onlyFiberCodesOfAList() async {
    // Arrange
    const code = '''
// ignore: unused_element, fiber_app_lints/use_format,fiber_tasks_lints/x
void _save() {}
''';

    // Assert
    await assertDiagnostics(code, [
      _code(code: code, text: 'fiber_app_lints/use_format'),
      _code(code: code, text: 'fiber_tasks_lints/x'),
    ]);
  }

  Future<void> test_typeLint() async {
    // Arrange
    const code = '''
// ignore: type = lint
int add(int first, int second) => first + second;
''';

    // Assert
    await assertDiagnostics(code, [_code(code: code, text: 'type = lint')]);
  }

  Future<void> test_itself() async {
    // Arrange
    const code = '''
// ignore: fiber_app_lints/no_fiber_ignore
int add(int first, int second) => first + second;
''';

    // Assert
    await assertDiagnostics(code, [_code(code: code, text: 'fiber_app_lints/no_fiber_ignore')]);
  }

  Future<void> test_endOfLineAndEndOfFile() async {
    // Arrange
    const code = '''
int add(int first, int second) => first + second; // ignore: fiber_app_lints/a
void save() {
  add(1, 2); //ignore: fiber_app_lints/b
}
// ignore_for_file: fiber_app_lints/c''';

    // Assert
    await assertDiagnostics(code, [
      _code(code: code, text: 'fiber_app_lints/a'),
      _code(code: code, text: 'fiber_app_lints/b'),
      _code(code: code, text: 'fiber_app_lints/c'),
    ]);
  }

  Future<void> test_commentsThatStay() async {
    // Arrange
    const code = '''
// ignore: unused_element, avoid_classes_with_only_static_members
void _save() {}

// ignore: fiber_app_lints/
// ignore: see fiber_app_lints/use_format
// ignore: unused_element because of fiber_app_lints/use_format
/// ignore_for_file: fiber_app_lints/use_format
/* ignore: fiber_app_lints/use_format */
// The rule fiber_app_lints/use_format is right.
// ignore: type=warning, fiber_app_lints.use_format
String load() => 'ignore: fiber_app_lints/use_format';
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_generatedFile() async {
    // Arrange
    final file = newFile(
      '$testPackageLibPath/tasks.g.dart',
      '// ignore: type=lint, fiber_app_lints/use_format\nvoid save() {}\n',
    );

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_testFile() async {
    // Arrange
    const code = '// ignore_for_file: fiber_app_lints/use_format\n';
    final file = newFile('$testPackageRootPath/test/tasks_test.dart', code);

    // Assert
    await assertDiagnosticsInFile(file.path, [_code(code: code, text: 'fiber_app_lints/use_format')]);
  }

  Future<void> test_fixRemovesTheLine() async {
    // Arrange
    const code = '''
void save() {
  // ignore: fiber_app_lints/use_format
  save();
}
''';
    await assertDiagnostics(code, [_code(code: code, text: 'fiber_app_lints/use_format')]);

    // Act
    final fixed = await FixRunner(result).fix(RemoveFiberIgnore.new);

    // Assert
    expect(fixed, '''
void save() {
  save();
}
''');
  }

  Future<void> test_fixRemovesTheEndOfLine() async {
    // Arrange
    const code = '''
void save() {
  save(); // ignore: fiber_app_lints/use_format
}
''';
    await assertDiagnostics(code, [_code(code: code, text: 'fiber_app_lints/use_format')]);

    // Act
    final fixed = await FixRunner(result).fix(RemoveFiberIgnore.new);

    // Assert
    expect(fixed, '''
void save() {
  save();
}
''');
  }

  Future<void> test_fixKeepsTheCodesAfter() async {
    // Arrange
    const code = '''
// ignore: fiber_app_lints/use_format,  unused_element
void _save() {}
''';
    await assertDiagnostics(code, [_code(code: code, text: 'fiber_app_lints/use_format')]);

    // Act
    final fixed = await FixRunner(result).fix(RemoveFiberIgnore.new);

    // Assert
    expect(fixed, '''
// ignore: unused_element
void _save() {}
''');
  }

  Future<void> test_fixKeepsTheCodesBefore() async {
    // Arrange
    const code = '''
// ignore: unused_element ,fiber_app_lints/use_format because
void _save() {}
''';
    await assertDiagnostics(code, [_code(code: code, text: 'fiber_app_lints/use_format')]);

    // Act
    final fixed = await FixRunner(result).fix(RemoveFiberIgnore.new);

    // Assert
    expect(fixed, '''
// ignore: unused_element because
void _save() {}
''');
  }

  /// The diagnostic on the first [text] of [code].
  ExpectedDiagnostic _code({required String code, required String text}) => lint(code.indexOf(text), text.length);
}
