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

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(WriteNameInSnakeCaseTest);
  });
}

/// Reports each string that is not in snake_case.
final class _TagFormat extends CodeRule {
  static const LintCode code = LintCode('tag_format', "'{0}' is not in snake_case.");

  _TagFormat() : super(code: code, description: 'A tag is in snake_case.');

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addSimpleStringLiteral(this, _Visitor(rule: this, context: context));
}

final class _Visitor extends RuleVisitor<_TagFormat> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    if (TextName(node.value).isSnakeCase) return;
    rule.reportAtNode(node, arguments: <Object>[node.value]);
  }
}

@reflectiveTest
final class WriteNameInSnakeCaseTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = _TagFormat();
    super.setUp();
  }

  Future<String> _fixed(String code) async {
    await assertDiagnostics(code, [lint(code.indexOf("'"), code.lastIndexOf("'") + 1 - code.indexOf("'"))]);
    return FixRunner(result).fix(WriteNameInSnakeCase.new);
  }

  Future<void> test_writesTheNameInSnakeCase() async {
    // Arrange
    const code = "String tag = 'taskList';\n";

    // Act
    final fixed = await _fixed(code);

    // Assert
    expect(fixed, "String tag = 'task_list';\n");
  }

  Future<void> test_leavesANameTheBuildWouldRefuse() async {
    // Arrange
    const code = "String tag = '2Fast';\n";

    // Act
    final fixed = await _fixed(code);

    // Assert
    expect(fixed, code);
  }

  Future<void> test_isAppliedEverywhere() async {
    // Arrange
    const code = "String tag = 'taskList';\n";
    await assertDiagnostics(code, [lint(code.indexOf("'"), "'taskList'".length)]);

    // Act
    final producer = await FixRunner(result).producer(WriteNameInSnakeCase.new);

    // Assert
    expect(producer.multiFixKind, WriteNameInSnakeCase.kind);
  }
}
