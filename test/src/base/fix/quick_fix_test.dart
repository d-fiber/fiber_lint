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

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:fiber_lint/fiber_lint.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(QuickFixTest);
  });
}

const FixKind _kind = FixKind('test.fix', DartFixKindPriority.standard, 'Test');

/// Reports each integer literal.
final class _Integers extends CodeRule {
  static const LintCode code = LintCode('integers', 'An integer.');

  _Integers() : super(code: code, description: 'Integers.');

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addIntegerLiteral(this, _Visitor(rule: this, context: context));
}

final class _Visitor extends RuleVisitor<_Integers> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitIntegerLiteral(IntegerLiteral node) {
    if (isGenerated) return;
    rule.reportAtNode(node);
  }
}

/// Writes the integer twice, as one edit of each kind.
final class _Twice extends SingleLocationFix with FileEdits {
  _Twice({required super.context}) : super(fixKind: _kind);

  /// How far the fix may be applied.
  CorrectionApplicability get reach => applicability;

  @override
  List<TextEdit> get edits => <TextEdit>[
    Insertion(offset: node.offset, text: '${node.toSource()} + '),
    Replacement.between(offset: node.offset, end: node.end, text: '2'),
  ];
}

/// Changes nothing.
final class _Nothing extends AcrossFilesFix with FileEdits {
  _Nothing({required super.context}) : super(fixKind: _kind);

  /// How far the fix may be applied.
  CorrectionApplicability get reach => applicability;

  @override
  List<TextEdit> get edits => const <TextEdit>[];
}

@reflectiveTest
final class QuickFixTest extends AnalysisRuleTest {
  static const String _code = 'int value = 1;\n';

  @override
  void setUp() {
    rule = _Integers();
    super.setUp();
  }

  Future<void> test_ruleIsNamedAfterItsCode() async {
    // Act
    final name = _Integers().name;

    // Assert
    expect(name, 'integers');
  }

  Future<void> test_singleLocationFixWritesItsEdits() async {
    // Arrange
    await assertDiagnostics(_code, [lint(12, 1)]);

    // Act
    final fixed = await FixRunner(result).fix(_Twice.new, isBulk: false);

    // Assert
    expect(fixed, 'int value = 1 + 2;\n');
  }

  Future<void> test_singleLocationFixIsNotApplicableInBulk() async {
    // Arrange
    await assertDiagnostics(_code, [lint(12, 1)]);

    // Act
    final producer = await FixRunner(result).producer(_Twice.new);

    // Assert
    expect((producer as _Twice).reach, CorrectionApplicability.singleLocation);
    expect(producer.multiFixKind, isNull);
  }

  Future<void> test_acrossFilesFixWithoutEditsChangesNothing() async {
    // Arrange
    await assertDiagnostics(_code, [lint(12, 1)]);

    // Act
    final fixed = await FixRunner(result).fix(_Nothing.new);
    final producer = await FixRunner(result).producer(_Nothing.new);

    // Assert
    expect(fixed, _code);
    expect((producer as _Nothing).reach, CorrectionApplicability.acrossFiles);
  }
}
