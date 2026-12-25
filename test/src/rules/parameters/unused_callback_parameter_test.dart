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
import 'package:fiber_lint/src/fixes/parameters/rename_to_wildcard.dart';
import 'package:fiber_lint/src/rules/parameters/unused_callback_parameter.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(UnusedCallbackParameterTest);
  });
}

@reflectiveTest
final class UnusedCallbackParameterTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = UnusedCallbackParameter();
    super.setUp();
  }

  Future<void> test_unusedParameters() async {
    // Arrange
    const code = '''
void build(int Function(int context, int provider, int child) builder) {}

void main() => build((context, provider, child) => provider);
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('(context,') + 1, 'context'.length),
      lint(code.indexOf(' child) =>') + 1, 'child'.length),
    ]);
  }

  Future<void> test_allRead() => assertNoDiagnostics('''
void change(void Function(int value) onChanged) {}

void main() => change((value) => print(value));
''');

  Future<void> test_wildcards() => assertNoDiagnostics('''
void build(int Function(int context, int provider, int child) builder) {}

void main() => build((_, provider, _) => provider);
''');

  Future<void> test_readInANestedCallback() => assertNoDiagnostics('''
void change(void Function(int value) onChanged) {}

void main() => change((value) {
  final read = () => value;
  print(read());
});
''');

  Future<void> test_namedParameter() => assertNoDiagnostics('''
void change(void Function({required int value}) onChanged) {}

void main() => change(({required value}) {});
''');

  Future<void> test_functionDeclaration() => assertNoDiagnostics('''
int twice(int value, int unused) => value * 2;
''');

  Future<void> test_unusedNameStartingWithUnderscore() async {
    // Arrange
    const code = '''
void change(void Function(int value) onChanged) {}

void main() => change((_value) {});
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('_value'), 6)]);
  }

  Future<void> test_onlyWritten() => assertNoDiagnostics('''
void change(int Function(int value) onChanged) {}

void main() => change((value) => value++);
''');

  Future<void> test_generatedFile() async {
    // Arrange
    final file = newFile(
      '$testPackageLibPath/tasks.g.dart',
      'void change(void Function(int value) onChanged) {}\n\n'
          'void main() => change((value) {});\n',
    );

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_languageWithoutWildcards() => assertNoDiagnostics('''
// @dart=3.6
void change(void Function(int value) onChanged) {}

void main() => change((value) {});
''');

  Future<void> test_fixOfATypedOptionalParameter() async {
    // Arrange
    const code = '''
void change(void Function([int value]) onChanged) {}

void main() => change(([int value = 0]) {});
''';
    await assertDiagnostics(code, [lint(code.indexOf('value = 0'), 5)]);

    // Act
    final fixed = await FixRunner(result).fix(RenameToWildcard.new);

    // Assert
    expect(fixed, code.replaceFirst('int value = 0', 'int _ = 0'));
  }
}
