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
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_lint/src/analysis/parity/parity_class.dart';

/// A warning on a field of a `Parity` class that its `props` leaves
/// out: two values that differ only by that field would be equal, and a set
/// would keep one of them.
///
/// Bad:
///
/// ```dart
/// final class Task with Parity {
///   final String id;
///   final String title;
///
///   const Task({required this.id, required this.title});
///
///   @override
///   void props(ParityProps props) => props.value('id', id);
/// }
/// ```
///
/// Good:
///
/// ```dart
///   @override
///   void props(ParityProps props) => props
///     ..value('id', id)
///     ..value('title', title);
/// ```
///
/// A subclass that adds a field and keeps the `props` of its superclass is
/// reported too. A field left out on purpose carries `@ParityIgnore()`.
/// The quick fix writes the missing fields at the end of `props`.
final class ParityMissingProp extends AnalysisRule {
  /// The diagnostic: `{0}` is the field, `{1}` the class.
  static const LintCode code = LintCode(
    'parity_missing_prop',
    "'{0}' is a field of {1} but not one of its props, so two values that "
        'differ only by it are equal.',
    correctionMessage:
        "Add ..value('{0}', {0}) to props, or mark the field "
        '@ParityIgnore() when equality should not depend on it.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  ParityMissingProp()
    : super(name: 'parity_missing_prop', description: 'The props of a Parity class name all its fields.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addClassDeclaration(this, _Visitor(rule: this, context: context));
}

/// Reports the fields that break [ParityMissingProp].
final class _Visitor extends SimpleAstVisitor<void> {
  final ParityMissingProp rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if ((context.currentUnit?.file.path ?? '').endsWith('.g.dart')) return;
    final parity = ParityClass.of(node);
    if (parity == null) return;
    final className = node.namePart.typeName;
    for (final field in parity.missing) {
      final name = field.name ?? '';
      final arguments = <Object>[name, className.lexeme];
      final token = _declarationOf(field: field, node: node)?.name ?? parity.props?.name ?? className;
      rule.reportAtToken(token, arguments: arguments);
    }
  }

  /// The declaration of [field] in the body of [node], or `null` when a
  /// superclass declares it.
  static VariableDeclaration? _declarationOf({required FieldElement field, required ClassDeclaration node}) {
    for (final member in node.body.members) {
      if (member is! FieldDeclaration) continue;
      for (final variable in member.fields.variables) {
        if (variable.declaredFragment?.element == field) return variable;
      }
    }
    return null;
  }
}
