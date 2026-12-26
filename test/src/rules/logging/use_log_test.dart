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
import 'package:fiber_lint/src/rules/logging/use_log.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(UseLogTest);
  });
}

/// `debugPrint`, declared as Flutter declares it.
const String _foundation = '''
typedef DebugPrintCallback = void Function(String? message, {int? wrapWidth});

DebugPrintCallback debugPrint = (String? message, {int? wrapWidth}) {};

void debugPrintSynchronously(String? message, {int? wrapWidth}) {}
''';

@reflectiveTest
final class UseLogTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = UseLog();
    newPackage('flutter').addFile('lib/foundation.dart', _foundation);
    super.setUp();
  }

  Future<void> _assertCall({required String code, required String call}) =>
      assertDiagnostics(code, [lint(code.indexOf(call), call.length)]);

  Future<void> test_print() async {
    // Arrange
    const code = "void save() => print('saved');\n";

    // Assert
    await _assertCall(code: code, call: "print('saved')");
  }

  Future<void> test_correctionNamesATypedMessage() async {
    // Arrange
    const call = "print('saved')";
    const code = 'void save() => $call;\n';

    // Assert
    await assertDiagnostics(code, [
      lint(
        code.indexOf(call),
        call.length,
        correctionContains: 'a message of a @Log group, such as log.tasks.saved().',
      ),
    ]);
  }

  Future<void> test_debugPrint() async {
    // Arrange
    const code = '''
import 'package:flutter/foundation.dart';

void save() => debugPrint('saved');
''';

    // Assert
    await _assertCall(code: code, call: "debugPrint('saved')");
  }

  Future<void> test_outputOfTheTerminalIsNotALog() async {
    // Arrange
    const code = '''
final class Sink {
  void write(Object? object) {}

  void writeln(Object? object) {}
}

final class Zone {
  static final Zone current = Zone();

  void print(String line) {}
}

final Sink stdout = Sink();
final Sink stderr = Sink();

void report(String text) {
  stdout.writeln(text);
  stderr.write(text);
  Zone.current.print(text);
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_ownFunctions() async {
    // Arrange
    const code = '''
void log(String message) {}

void save() => log('saved');
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_commandLineTool() async {
    // Arrange
    final file = newFile('$testPackageRootPath/bin/tool.dart', "void main() => print('done');\n");

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_tearOff() async {
    // Arrange
    const code = "void save() => <String>['saved'].forEach(print);\n";

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('print'), 5)]);
  }

  Future<void> test_prefixedCallAndTearOff() async {
    // Arrange
    const code = """
import 'dart:core' as core;

import 'package:flutter/foundation.dart' as foundation;

void save() => core.print('saved');
void load() => foundation.debugPrint('loaded');
void each() => <core.String>['a'].forEach(foundation.debugPrint);
""";

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf("core.print('saved')"), "core.print('saved')".length),
      lint(code.indexOf("foundation.debugPrint('loaded')"), "foundation.debugPrint('loaded')".length),
      lint(code.indexOf('foundation.debugPrint);'), 'foundation.debugPrint'.length),
    ]);
  }

  Future<void> test_debugPrintSynchronously() async {
    // Arrange
    const code = '''
import 'package:flutter/foundation.dart';

void save() => debugPrintSynchronously('saved');
''';

    // Assert
    await _assertCall(code: code, call: "debugPrintSynchronously('saved')");
  }

  Future<void> test_silencedDebugPrint() async {
    // Arrange
    const code = '''
import 'package:flutter/foundation.dart' show debugPrint;

void silence() => debugPrint = (String? message, {int? wrapWidth}) {};
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_folderNamedToolInLib() async {
    // Arrange
    const code = "void save() => print('saved');\n";
    final file = newFile('$testPackageLibPath/src/tool/save.dart', code);

    // Assert
    await assertDiagnosticsInFile(file.path, [lint(code.indexOf("print('saved')"), "print('saved')".length)]);
  }

  Future<void> test_toolFolderOfThePackage() async {
    // Arrange
    final file = newFile('$testPackageRootPath/tool/release.dart', "void main() => print('done');\n");

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_generatedFile() async {
    // Arrange
    final file = newFile('$testPackageLibPath/save.g.dart', "void save() => print('saved');\n");

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_fiberLogItselfIsLeftAlone() async {
    // Arrange
    newFile('$testPackageRootPath/log/pubspec.yaml', 'name: fiber_log\n');
    final file = newFile(
      '$testPackageRootPath/log/lib/src/console/log_console.dart',
      'void write(String line) => print(line);\n',
    );

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_exampleOfFiberLogIsReported() async {
    // Arrange
    const code = "void main() => print('done');\n";
    newFile('$testPackageRootPath/log/pubspec.yaml', 'name: fiber_log\n');
    newFile('$testPackageRootPath/log/example/pubspec.yaml', 'name: log_example\n');
    final file = newFile('$testPackageRootPath/log/example/lib/main.dart', code);

    // Assert
    await assertDiagnosticsInFile(file.path, [lint(code.indexOf("print('done')"), "print('done')".length)]);
  }

  Future<void> test_anotherPackageIsReported() async {
    // Arrange
    const code = "void save() => print('saved');\n";
    newFile('$testPackageRootPath/tasks/pubspec.yaml', 'name: fiber_tasks\n');
    final file = newFile('$testPackageRootPath/tasks/lib/tasks.dart', code);

    // Assert
    await assertDiagnosticsInFile(file.path, [lint(code.indexOf("print('saved')"), "print('saved')".length)]);
  }
}
