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

/// A warning on a function, a method or a constructor with two positional
/// parameters or more: one parameter stays positional, from two on they are
/// all named.
///
/// A call then says what each value is, and two values of the same type
/// cannot be swapped by mistake.
///
/// Bad, then good:
///
/// ```dart
/// void move(Task task, int index) {}
/// move(task, 2);
///
/// void move({required Task task, required int index}) {}
/// move(task: task, index: 2);
/// ```
///
/// A method that overrides another one keeps the parameters it inherits,
/// an operator keeps those Dart gives it, and an `external` function keeps
/// those of the native or JavaScript function it binds. Callbacks are not reported:
/// their parameters are positional, as `positional_callback_parameters`
/// asks.
///
/// A function that Dart calls itself keeps the positional parameters Dart
/// gives it: one passed as a value in its library, as `tasks.sort(compare)`
/// or `values.reduce(add)`, and one shaped as a `Comparator`, two values of
/// one type, other than a number, that give an `int`:
///
/// ```dart
/// int compare(Task a, Task b) => a.cost.compareTo(b.cost);
/// tasks.sort(compare);
/// ```
final class NamedParametersFromTwo extends AnalysisRule {
  /// The diagnostic: `{0}` is the function, `{1}` the number of positional
  /// parameters.
  static const LintCode code = LintCode(
    'named_parameters_from_two',
    "'{0}' takes {1} positional parameters.",
    correctionMessage:
        'Make them named, such as '
        'move({required Task task, required int index}).',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  NamedParametersFromTwo()
    : super(
        name: 'named_parameters_from_two',
        description: 'One parameter stays positional; from two on, they are named.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addFunctionDeclaration(this, visitor)
      ..addMethodDeclaration(this, visitor)
      ..addConstructorDeclaration(this, visitor);
  }
}

/// Reports the declarations that break [NamedParametersFromTwo].
final class _Visitor extends SimpleAstVisitor<void> {
  final NamedParametersFromTwo rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (node.externalKeyword != null) return;
    if (_isGivenToDart(node.declaredFragment?.element)) return;
    _check(parameters: node.functionExpression.parameters, name: node.name.lexeme);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (node.externalKeyword != null ||
        node.isOperator ||
        node.isSetter ||
        InheritedMember.overrides(node.declaredFragment?.element) ||
        _isGivenToDart(node.declaredFragment?.element)) {
      return;
    }
    _check(parameters: node.parameters, name: node.name.lexeme);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    if (node.externalKeyword != null) return;
    final type = node.typeName?.name ?? '';
    final name = node.name?.lexeme;
    _check(parameters: node.parameters, name: name == null ? type : '$type.$name');
  }

  /// Whether Dart calls [function] itself, so its parameters stay as Dart
  /// gives them: it has the shape of a `Comparator`, or some code of its
  /// library passes it as a value.
  bool _isGivenToDart(ExecutableElement? function) {
    if (function == null) return false;
    final parameters = function.formalParameters;
    if (parameters.length == 2 &&
        parameters.every((parameter) => parameter.isRequiredPositional) &&
        parameters.first.type == parameters.last.type &&
        !parameters.first.type.isDartCoreNum &&
        !parameters.first.type.isDartCoreInt &&
        !parameters.first.type.isDartCoreDouble &&
        function.returnType.isDartCoreInt) {
      return true;
    }
    final tearOffs = _TearOffs(function);
    for (final unit in context.allUnits) {
      unit.unit.accept(tearOffs);
      if (tearOffs.isFound) return true;
    }
    return false;
  }

  void _check({required FormalParameterList? parameters, required String name}) {
    final path = context.currentUnit?.file.path ?? '';
    if (parameters == null || path.endsWith('.g.dart')) return;
    final positional = parameters.parameters.where((parameter) => parameter.isPositional).length;
    if (positional < 2) return;
    rule.reportAtNode(parameters, arguments: <Object>[name, positional]);
  }
}

/// Finds whether [function] is named as a value, not called: given to
/// another function, kept in a variable or returned.
final class _TearOffs extends RecursiveAstVisitor<void> {
  final ExecutableElement function;
  bool isFound = false;

  _TearOffs(this.function);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!isFound &&
        !node.inDeclarationContext() &&
        node.element?.baseElement == function.baseElement &&
        !_isCalled(node)) {
      isFound = true;
    }
  }

  /// Whether [node] is the name of a call, as `compare(a, b)` or
  /// `Sorter.compare(a, b)`, rather than the value of the function.
  static bool _isCalled(SimpleIdentifier node) {
    final parent = node.parent;
    return switch (parent) {
      MethodInvocation(:final methodName) => identical(methodName, node),
      PrefixedIdentifier(:final identifier) when identical(identifier, node) => _isCalledWhole(parent),
      PropertyAccess(:final propertyName) when identical(propertyName, node) => _isCalledWhole(parent),
      FunctionExpressionInvocation(:final function) => identical(function, node),
      _ => false,
    };
  }

  static bool _isCalledWhole(Expression expression) {
    final parent = expression.parent;
    return parent is FunctionExpressionInvocation && identical(parent.function, expression);
  }
}
