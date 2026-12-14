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

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_lint/src/analysis/members/field_order.dart';
import 'package:fiber_lint/src/analysis/members/service_class.dart';

/// A warning on a field written below a constructor or a method: a class
/// reads from the top, what it holds first, then how it is made, then what
/// it does.
///
/// Bad:
///
/// ```dart
/// final class CounterState {
///   CounterState({required this.count});
///
///   int count;
/// }
/// ```
///
/// Good:
///
/// ```dart
/// final class CounterState {
///   int count;
///
///   CounterState({required this.count});
/// }
/// ```
///
/// The quick fix moves the fields up, with their comments, in the order they
/// were written.
///
/// A service, marked `@Service()` or extending `ServiceImpl`, is left to
/// the rule that orders its members: its fields that no constructor sets
/// come below its constructors.
final class FieldsFirst extends AnalysisRule {
  /// The diagnostic: `{0}` is the field.
  static const LintCode code = LintCode(
    'fields_first',
    "'{0}' is a field, so it comes before the constructors and the methods.",
    correctionMessage: 'Move it to the top of the class.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  FieldsFirst()
    : super(
        name: 'fields_first',
        description:
            'The fields of a class come before its constructors and its '
            'methods.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addFieldDeclaration(this, _Visitor(rule: this, context: context));
}

/// Reports the fields that break [FieldsFirst].
final class _Visitor extends SimpleAstVisitor<void> {
  final FieldsFirst rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if ((context.currentUnit?.file.path ?? '').endsWith('.g.dart')) return;
    if (ServiceClass.isImplementation(node.parent?.parent)) return;
    final members = FieldOrder.membersOf(node.parent);
    final first = members.indexWhere((member) => member is! FieldDeclaration);
    if (first < 0 || members.indexOf(node) < first) return;
    final name = node.fields.variables.first.name;
    rule.reportAtToken(name, arguments: <Object>[name.lexeme]);
  }
}
