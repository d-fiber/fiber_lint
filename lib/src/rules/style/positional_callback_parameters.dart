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
import 'package:fiber_lint/src/analysis/members/inherited_member.dart';

/// A warning on a callback type with named parameters: the parameters of a
/// `Function` type, a function `typedef` or a function-typed parameter are
/// positional.
///
/// A closure then reads like the call that runs it, `(context, error) =>`,
/// and keeps the short names it wants. The names in the type still say what
/// each value is.
///
/// Bad, then good:
///
/// ```dart
/// typedef ErrorBuilder = Widget Function({
///   required BuildContext context,
///   required Object error,
/// });
///
/// typedef ErrorBuilder = Widget Function(BuildContext context, Object error);
/// ```
///
/// A member that overrides another one keeps the types it inherits, and is
/// not reported. Functions, methods and constructors are the concern of
/// `named_parameters_from_two`.
final class PositionalCallbackParameters extends AnalysisRule {
  /// The diagnostic: `{0}` is the number of named parameters.
  static const LintCode code = LintCode(
    'positional_callback_parameters',
    'This callback type takes {0} named parameters.',
    correctionMessage:
        'Make them positional, such as '
        'Widget Function(BuildContext context, Object error).',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  PositionalCallbackParameters()
    : super(name: 'positional_callback_parameters', description: 'The parameters of a callback type are positional.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addGenericFunctionType(this, visitor)
      ..addFunctionTypeAlias(this, visitor)
      ..addFunctionTypedFormalParameterSuffix(this, visitor);
  }
}

/// Reports the callback types that break [PositionalCallbackParameters].
final class _Visitor extends SimpleAstVisitor<void> {
  final PositionalCallbackParameters rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitGenericFunctionType(GenericFunctionType node) => _check(node.parameters);

  @override
  void visitFunctionTypeAlias(FunctionTypeAlias node) => _check(node.parameters);

  @override
  void visitFunctionTypedFormalParameterSuffix(FunctionTypedFormalParameterSuffix node) =>
      _check(node.formalParameters);

  void _check(FormalParameterList parameters) {
    final path = context.currentUnit?.file.path ?? '';
    final named = parameters.parameters.where((parameter) => parameter.isNamed).length;
    if (named == 0 || path.endsWith('.g.dart') || InheritedMember.overrides(_declaringMember(parameters))) {
      return;
    }
    rule.reportAtNode(parameters, arguments: <Object>[named]);
  }

  /// The method or the field whose signature holds [node], or `null` when
  /// [node] is written elsewhere, such as in a body or a `typedef`.
  static Element? _declaringMember(AstNode node) {
    for (var parent = node.parent; parent != null; parent = parent.parent) {
      switch (parent) {
        case FunctionBody():
        case CompilationUnitMember():
          return null;
        case MethodDeclaration():
          return parent.declaredFragment?.element;
        case FieldDeclaration():
          return parent.fields.variables.firstOrNull?.declaredFragment?.element;
      }
    }
    return null;
  }
}
