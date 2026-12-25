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

import 'package:fiber_lint/src/rules/comments/no_fiber_ignore.dart';
import 'package:fiber_lint/src/rules/style/boolean_name_is.dart';
import 'package:fiber_lint/src/rules/style/prefer_arrow_body.dart';
import 'package:fiber_lint/src/rules/types/single_value_holder.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../support/fix_check.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoFiberIgnoreScopeTest);
    defineReflectiveTests(SingleValueHolderScopeTest);
    defineReflectiveTests(GeneratedFilesTest);
    defineReflectiveTests(GeneratedHeaderTest);
  });
}

/// `no_fiber_ignore` on the ignore comments of the plugin of this very package.
@reflectiveTest
final class NoFiberIgnoreScopeTest extends FixCheckTest {
  @override
  void setUp() {
    rule = NoFiberIgnore();
    super.setUp();
  }

  Future<void> test_ignoreOfTheFiberLintPluginIsReported() async {
    // Arrange
    const code = '''
// ignore: fiber_lint/prefer_arrow_body
int twice(int value) {
  return value * 2;
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('fiber_lint/'), 'fiber_lint/prefer_arrow_body'.length)]);
  }

  Future<void> test_ignoreForFileOfTheFiberLintPluginIsReported() async {
    // Arrange
    const code = '''
// ignore_for_file: fiber_lint/boolean_name_is
const bool done = false;
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('fiber_lint/'), 'fiber_lint/boolean_name_is'.length)]);
  }

  Future<void> test_typeLintInCapitalsIsReported() async {
    // Arrange
    const code = '''
// ignore: type=LINT
const bool done = false;
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('type=LINT'), 'type=LINT'.length)]);
  }
}

/// `single_value_holder` on generated parts and on classes that hold state rather than constants.
@reflectiveTest
final class SingleValueHolderScopeTest extends FixCheckTest {
  @override
  void setUp() {
    rule = SingleValueHolder();
    super.setUp();
  }

  Future<void> test_generatedPartIsLeftAlone() async {
    // Arrange
    final part = newFile('$testPackageLibPath/test.g.dart', '''
part of 'test.dart';

enum _Only { one }

_Only get only => _Only.one;
''');
    newFile(testFilePath, "part 'test.g.dart';\n");

    // Assert
    await assertNoDiagnosticsInFile(part.path);
  }

  Future<void> test_instanceStateIsNotAConstant() async {
    // Assert
    await assertNoDiagnostics('''
final class Cache {
  final Map<String, int> entries = <String, int>{};
}
''');
  }
}

/// `boolean_name_is` on the files that a generator writes, whatever their name.
@reflectiveTest
final class GeneratedFilesTest extends FixCheckTest {
  @override
  void setUp() {
    rule = BooleanNameIs();
    super.setUp();
  }

  Future<void> test_freezedFileIsLeftAlone() async {
    // Arrange
    final file = newFile('$testPackageLibPath/task.freezed.dart', 'const bool done = false;\n');

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_mocksFileIsLeftAlone() async {
    // Arrange
    final file = newFile('$testPackageLibPath/task.mocks.dart', 'const bool done = false;\n');

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_fileWithTheGeneratedHeaderIsLeftAlone() async {
    // Arrange
    final file = newFile(
      '$testPackageLibPath/routes.dart',
      '// GENERATED CODE - DO NOT MODIFY BY HAND\n\nconst bool done = false;\n',
    );

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_fileThatOnlyMentionsGeneratedCodeLaterIsChecked() async {
    // Arrange
    const code = '''
const bool done = false;

// GENERATED CODE - DO NOT MODIFY BY HAND
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('done'), 'done'.length)]);
  }
}

/// `prefer_arrow_body`, a rule built on `RuleVisitor`, on a file with the header of generated code.
@reflectiveTest
final class GeneratedHeaderTest extends FixCheckTest {
  @override
  void setUp() {
    rule = PreferArrowBody();
    super.setUp();
  }

  Future<void> test_fileWithTheGeneratedHeaderIsLeftAlone() async {
    // Arrange
    final file = newFile(
      '$testPackageLibPath/routes.dart',
      '// GENERATED CODE - DO NOT MODIFY BY HAND\n\nint twice(int value) {\n  return value * 2;\n}\n',
    );

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }
}
