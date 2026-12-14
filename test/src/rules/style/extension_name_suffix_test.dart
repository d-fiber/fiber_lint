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
import 'package:fiber_lint/src/fixes/style/add_extension_suffix.dart';
import 'package:fiber_lint/src/rules/style/extension_name_suffix.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ExtensionNameSuffixTest);
  });
}

@reflectiveTest
final class ExtensionNameSuffixTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = ExtensionNameSuffix();
    super.setUp();
  }

  Future<void> test_withoutSuffix() async {
    // Arrange
    const code = '''
extension NumberLimits on num {
  num get half => this / 2;
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('NumberLimits'), 'NumberLimits'.length)]);
  }

  Future<void> test_withSuffix() async {
    // Assert
    await assertNoDiagnostics('''
extension NumberExtension on num {
  num get half => this / 2;
}
''');
  }

  Future<void> test_privateOrUnnamed() async {
    // Assert
    await assertNoDiagnostics('''
extension _Limits on num {
  num get half => this / 2;
}

extension on int {
  int get twice => this * 2;
}

int twice(int value) => value.twice + _Limits(value).half.toInt();
''');
  }

  Future<void> test_generatedFile() async {
    // Arrange
    final file = newFile(
      '$testPackageLibPath/tasks.g.dart',
      'extension NumberLimits on num {\n  num get half => this / 2;\n}\n',
    );

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_extensionType() async {
    // Assert
    await assertNoDiagnostics('''
extension type Meters(num value) {
  num get half => value / 2;
}
''');
  }

  Future<void> test_fixRenamesTheUsesOfTheFile() async {
    // Arrange
    const code = '''
/// Read as [NumberLimits].
extension NumberLimits on num {
  static const num zero = 0;

  num get half => this / 2;
}

num quarter(num value) => NumberLimits(value).half / 2 + NumberLimits.zero;
''';
    await assertDiagnostics(code, [lint(code.indexOf('NumberLimits on'), 'NumberLimits'.length)]);

    // Act
    final fixed = await FixRunner(result).fix(AddExtensionSuffix.new);

    // Assert
    expect(fixed, code.replaceAll('NumberLimits', 'NumberLimitsExtension'));
  }
}
