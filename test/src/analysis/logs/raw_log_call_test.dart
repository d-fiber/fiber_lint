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

import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:fiber_lint/fiber_lint.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(RawLogCallTest);
  });
}

/// The logger of fiber_log: a writer, and a class of static methods.
const String _log = '''
final class LogWriter {
  const LogWriter();

  void info({required String message}) {}

  void log({required String message}) {}
}

const LogWriter log = LogWriter();

abstract final class Logan {
  static void info({required String message}) {}
}
''';

/// Reports each raw log call with its severity, its annotation and whether
/// it is static, so a test reads what [RawLogCall] found.
final class _RawLogs extends CodeRule {
  static const LintCode code = LintCode('raw_logs', "'{0}' '{1}' '{2}'");

  final bool isUnresolvedStaticKept;

  _RawLogs({this.isUnresolvedStaticKept = false}) : super(code: code, description: 'Raw log calls.');

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addMethodInvocation(this, _Visitor(rule: this, context: context));
}

final class _Visitor extends RuleVisitor<_RawLogs> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final call = RawLogCall.of(node, isUnresolvedStaticKept: rule.isUnresolvedStaticKept);
    if (call == null) return;
    rule.reportAtNode(node, arguments: <Object>[call.severity, call.annotation ?? 'none', '${call.isStatic}']);
  }
}

@reflectiveTest
final class RawLogCallTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = _RawLogs();
    newPackage('fiber_log').addFile('lib/log.dart', _log);
    super.setUp();
  }

  Future<void> test_writerCall() async {
    // Arrange
    const code = "import 'package:fiber_log/log.dart';\n\nvoid save() => log.info(message: 'saved');\n";
    const call = "log.info(message: 'saved')";

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf(call), call.length, messageContainsAll: <String>["'info'", "'InfoLog'", "'false'"]),
    ]);
  }

  Future<void> test_logHasNoAnnotation() async {
    // Arrange
    const code = "import 'package:fiber_log/log.dart';\n\nvoid save() => log.log(message: 'saved');\n";
    const call = "log.log(message: 'saved')";

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf(call), call.length, messageContainsAll: <String>["'log'", "'none'"]),
    ]);
  }

  Future<void> test_staticCall() async {
    // Arrange
    const code = "import 'package:fiber_log/log.dart';\n\nvoid save() => Logan.info(message: 'saved');\n";
    const call = "Logan.info(message: 'saved')";

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf(call), call.length, messageContainsAll: <String>["'info'", "'true'"]),
    ]);
  }

  Future<void> test_staticCallWhenUnresolvedOnesAreKept() async {
    // Arrange
    rule = _RawLogs(isUnresolvedStaticKept: true);
    const code = "import 'package:fiber_log/log.dart';\n\nvoid save() => Logan.info(message: 'saved');\n";
    const call = "Logan.info(message: 'saved')";

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf(call), call.length, messageContainsAll: <String>["'true'"]),
    ]);
  }

  Future<void> test_otherClassIsLeft() async {
    // Arrange
    const code = '''
final class Logger {
  static void info({required String message}) {}
}

void save() => Logger.info(message: 'saved');
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_otherMethodIsLeft() async {
    // Arrange
    const code = "import 'package:fiber_log/log.dart';\n\nvoid save() => log.toString();\n";

    // Assert
    await assertNoDiagnostics(code);
  }

  void test_annotations() {
    // Act
    final annotations = RawLogCall.severities.values.toList();

    // Assert
    expect(annotations, <String?>['TraceLog', 'DebugLog', 'InfoLog', 'WarningLog', 'ErrorLog', 'FatalLog', null]);
  }
}
