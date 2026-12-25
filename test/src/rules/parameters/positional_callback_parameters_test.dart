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
import 'package:fiber_lint/src/rules/parameters/positional_callback_parameters.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(PositionalCallbackParametersTest);
  });
}

@reflectiveTest
final class PositionalCallbackParametersTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = PositionalCallbackParameters();
    super.setUp();
  }

  Future<void> _assertList({required String code, required String list}) =>
      assertDiagnostics(code, [lint(code.indexOf(list), list.length)]);

  Future<void> test_typedef() async {
    // Arrange
    const code = 'typedef Mapper = int Function({required int value, int step});\n';

    // Assert
    await _assertList(code: code, list: '({required int value, int step})');
  }

  Future<void> test_fieldType() async {
    // Arrange
    const code = '''
final class Button {
  final void Function({required int count}) onTap;

  Button(this.onTap);
}
''';

    // Assert
    await _assertList(code: code, list: '({required int count})');
  }

  Future<void> test_functionTypedParameter() async {
    // Arrange
    // The latest language versions refuse this syntax, which a library written for an older one still uses.
    const code = '// @dart = 3.12\nvoid run(void each({required int index})) {}\n';

    // Assert
    await _assertList(code: code, list: '({required int index})');
  }

  Future<void> test_positionalCallback() async {
    // Arrange
    const code = '''
typedef Mapper = int Function(int value, int step);

void run({required void Function(int index, String name) each}) {}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_functionWithNamedParameters() async {
    // Arrange
    const code = 'void move({required int from, required int to}) {}\n';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_generatedFile() async {
    // Arrange
    final file = newFile('$testPackageLibPath/mapper.g.dart', 'typedef Mapper = int Function({required int value});\n');

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_override() async {
    // Arrange
    const code = '''
abstract class Tasks {
  void each(void Function({required int index}) action);

  int Function({required int index}) get mapper;
}

class Store implements Tasks {
  @override
  void each(void Function({required int index}) action) {}

  @override
  final int Function({required int index}) mapper = _map;

  static int _map({required int index}) => index;
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('({required int index}) action);'), 22),
      lint(code.indexOf('({required int index}) get'), 22),
    ]);
  }

  Future<void> test_typeInTheBodyOfAnOverride() async {
    // Arrange
    const code = '''
class Store {
  @override
  String toString() {
    final void Function({required int index}) each = ({required index}) {};
    each(index: 0);
    return 'Store';
  }
}
''';

    // Assert
    await _assertList(code: code, list: '({required int index})');
  }
}
