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
import 'package:fiber_lint/src/analysis/parity/parity_class.dart';

/// A warning on a prop of a `Parity` class that does not give one of its
/// fields as it should: a getter or a computation, a field given twice
/// or under another name, or a field marked `@ParityIgnore()`.
///
/// The props are the fields, once each, under their own name, so
/// `toString` reads like the class and `==` compares what the value holds.
///
/// Bad, then good:
///
/// ```dart
/// @override
/// void props(ParityProps props) => props
///   ..value('id', id)
///   ..value('count', tasks.length)
///   ..value('name', title);
///
/// @override
/// void props(ParityProps props) => props
///   ..value('id', id)
///   ..value('tasks', tasks)
///   ..value('title', title);
/// ```
///
/// The quick fix writes `props` again from the fields of the class.
final class ParityUnknownProp extends AnalysisRule {
  /// The diagnostic: `{0}` is the name given, `{1}` what is wrong.
  static const LintCode code = LintCode(
    'parity_unknown_prop',
    "The prop '{0}' {1}.",
    correctionMessage:
        'Give each field of the class once, under its own name, and nothing '
        'else.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  ParityUnknownProp()
    : super(
        name: 'parity_unknown_prop',
        description:
            'The props of a Parity class are its fields, once each, under '
            'their own name.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addClassDeclaration(this, _Visitor(rule: this, context: context));
}

/// Reports the props that break [ParityUnknownProp].
final class _Visitor extends SimpleAstVisitor<void> {
  final ParityUnknownProp rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if ((context.currentUnit?.file.path ?? '').endsWith('.g.dart')) return;
    final parity = ParityClass.of(node);
    if (parity == null) return;
    final className = node.namePart.typeName.lexeme;
    for (final unknown in parity.unknown) {
      final field = unknown.prop.field?.name ?? '';
      final problem = switch (unknown.problem) {
        UnknownPropProblem.notAField => 'is not a field of $className',
        UnknownPropProblem.repeated => "gives the field '$field' a second time",
        UnknownPropProblem.otherName => "gives the field '$field' under another name",
        UnknownPropProblem.ignored => "gives '$field', which @ParityIgnore() leaves out of equality",
      };
      rule.reportAtNode(unknown.prop.node, arguments: <Object>[unknown.prop.name ?? '?', problem]);
    }
  }
}
