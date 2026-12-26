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
import 'package:fiber_lint/src/analysis/control/guard_clause.dart';
import 'package:fiber_lint/src/analysis/library/generated_file.dart';
import 'package:fiber_lint/src/base/rule/code_rule.dart';
import 'package:fiber_lint/src/base/rule/rule_visitor.dart';

/// A warning on an `if` whose block only holds a `return`, a `continue` or
/// a `break`: a guard is read in one glance when it holds on one line.
///
/// Bad, then good:
///
/// ```dart
/// if (disposed) {
///   return;
/// }
///
/// if (disposed) return;
/// ```
///
/// An `if` with an `else`, the `else if` of another `if`, a block with a
/// comment in it or before it, or a guard that would not hold within 120
/// columns keeps its block: `dart format` writes an unbraced branch of an
/// `if` chain over two lines.
final class GuardOnOneLine extends CodeRule {
  /// The diagnostic: `{0}` is the statement of the block.
  static const LintCode code = LintCode(
    'guard_on_one_line',
    "This block only holds '{0}'.",
    correctionMessage: "Write it after the condition: 'if (...) {0}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  GuardOnOneLine()
    : super(
        code: code,
        description:
            'An if that only returns, continues or breaks is written on one '
            'line, without braces.',
      );

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    registry.addIfStatement(this, _Visitor(rule: this, context: context));
  }
}

/// Reports the blocks that break [GuardOnOneLine].
final class _Visitor extends RuleVisitor<GuardOnOneLine> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitIfStatement(IfStatement node) {
    final unit = context.currentUnit;
    if (unit == null || isGeneratedUnit(context)) return;
    final guard = GuardClause.of(statement: node, content: unit.content);
    if (guard == null) return;
    rule.reportAtNode(node.thenStatement, arguments: <Object>[guard.jump]);
  }
}
