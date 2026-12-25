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
import 'package:fiber_lint/src/analysis/functions/tear_off.dart';
import 'package:fiber_lint/src/analysis/members/inherited_member.dart';
import 'package:fiber_lint/src/analysis/names/boolean_declaration.dart';

/// A warning on a function, a method or a constructor whose only parameter
/// is a required named one: a single parameter is positional.
///
/// The name of the function already says what its value is, so the call
/// reads without the label. It is the other half of
/// `named_parameters_from_two`, which names the parameters from two on.
///
/// Bad, then good:
///
/// ```dart
/// void close({required bool isForced}) {}
/// close(isForced: true);
///
/// void close(bool isForced) {}
/// close(true);
/// ```
///
/// An optional named parameter stays named, with a default value or
/// nullable: a call that leaves it out reads the same, and one that gives
/// it says what it is. Both are good:
///
/// ```dart
/// void close({bool isForced = false}) {}
/// void close({bool? isForced}) {}
/// ```
///
/// A `this.` parameter is reported as any other, so a class with one field
/// is built as `Point(this.x)`.
///
/// Left alone, as their parameters come from elsewhere:
///
/// - a method that overrides another one, which keeps the parameters it
///   inherits; the method it overrides is reported, and the quick fix
///   changes the overrides with it;
/// - a `super.` parameter, which follows the constructor it passes to, as
///   `({super.key})`;
/// - an operator, a setter, an `external` function and a redirecting
///   factory;
/// - a function that Dart calls itself, passed as a value in its library,
///   and a constructor that a factory redirects to;
/// - the constructor of a `@Table`, a `@DatabaseView` or a `@NavigatorView`
///   class, whose generated code sets the fields by name, the methods of a
///   `@Log` class of fiber_log, whose generated code takes each value by name,
///   the methods of an `@Analytics` class of fiber_services_analytika, whose
///   generated code takes each field of the event by name, and the functions
///   of a Pigeon file, which describe a native API.
///
/// The quick fix writes the parameter positional, with the overrides and
/// the `super.` parameters that follow it, then removes the label of every
/// call, in every file of the package.
final class SingleParameterPositional extends AnalysisRule {
  /// The annotations of the classes whose generated code builds them with
  /// named parameters.
  static const List<String> namedBuildAnnotations = <String>['Table', 'DatabaseView', 'NavigatorView'];

  /// The annotations of the classes whose generated code calls their
  /// methods with named parameters, or implements them so.
  static const List<String> namedCallAnnotations = <String>['Analytics', 'Log', 'LogMessages'];

  /// The diagnostic: `{0}` is the function, `{1}` its parameter, `{2}`
  /// the function with it positional.
  static const LintCode code = LintCode(
    'single_parameter_positional',
    "'{0}' takes its only parameter, '{1}', as a named one.",
    correctionMessage: 'Make it positional: {2}.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  SingleParameterPositional()
    : super(
        name: 'single_parameter_positional',
        description: 'A single parameter is positional; from two on, they are named.',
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

/// Reports the declarations that break [SingleParameterPositional].
final class _Visitor extends SimpleAstVisitor<void> {
  final SingleParameterPositional rule;
  final RuleContext context;

  LibraryElement? _library;
  TornOffFunctions? _tornOff;
  List<Element>? _redirectTargets;

  _Visitor({required this.rule, required this.context});

  /// The functions of the library that are torn off, read once per library.
  TornOffFunctions get _tornOffFunctions {
    _forget();
    return _tornOff ??= TornOffFunctions.of(<CompilationUnit>[for (final unit in context.allUnits) unit.unit]);
  }

  /// The constructors a factory of the library redirects to, read once per
  /// library.
  List<Element> get _redirectedTo {
    _forget();
    final cached = _redirectTargets;
    if (cached != null) return cached;
    final finder = _RedirectFinder();
    for (final unit in context.allUnits) {
      unit.unit.accept(finder);
    }
    return _redirectTargets = finder.targets;
  }

  /// Forgets what was read of another library than the current one.
  void _forget() {
    final library = context.libraryElement;
    if (identical(library, _library)) return;
    _library = library;
    _tornOff = null;
    _redirectTargets = null;
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (node.externalKeyword != null || node.isSetter) return;
    _check(
      parameters: node.functionExpression.parameters,
      name: node.name.lexeme,
      function: node.declaredFragment?.element,
    );
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final element = node.declaredFragment?.element;
    if (node.externalKeyword != null ||
        node.isOperator ||
        node.isSetter ||
        overridesInherited(element) ||
        (element != null &&
            _isAnnotated(owner: element.enclosingElement, names: SingleParameterPositional.namedCallAnnotations))) {
      return;
    }
    _check(parameters: node.parameters, name: node.name.lexeme, function: element);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    if (node.externalKeyword != null || node.redirectedConstructor != null) return;
    final element = node.declaredFragment?.element;
    if (element == null ||
        _isAnnotated(owner: element.enclosingElement, names: SingleParameterPositional.namedBuildAnnotations)) {
      return;
    }
    final type = node.typeName?.name ?? '';
    final name = node.name?.lexeme;
    _check(parameters: node.parameters, name: name == null ? type : '$type.$name', function: element);
  }

  void _check({required FormalParameterList? parameters, required String name, required ExecutableElement? function}) {
    final unit = context.currentUnit;
    final path = unit?.file.path ?? '';
    if (parameters == null || function == null || path.endsWith('.g.dart')) return;
    if (unit != null && isPigeonInput(unit.unit)) return;
    final all = parameters.parameters;
    if (all.length != 1) return;
    final parameter = all.single;
    if (!parameter.isRequiredNamed || parameter is SuperFormalParameter) return;
    if (_tornOffFunctions.contains(function)) return;
    if (function is ConstructorElement && _redirectedTo.contains(function.baseElement)) return;
    final positional = parameter.toSource().replaceFirst(RegExp(r'^required\s+'), '');
    rule.reportAtNode(parameters, arguments: <Object>[name, parameter.name?.lexeme ?? '', '$name($positional)']);
  }

  /// Whether [owner] has one of the annotations [names].
  static bool _isAnnotated({required Element? owner, required List<String> names}) =>
      owner != null &&
      owner.metadata.annotations.any((annotation) {
        final element = annotation.element;
        final name = element is ConstructorElement ? element.enclosingElement.name : element?.name;
        return names.contains(name);
      });
}

/// Collects the constructors that the factories redirect to.
final class _RedirectFinder extends RecursiveAstVisitor<void> {
  final List<Element> targets = <Element>[];

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final target = node.redirectedConstructor?.element?.baseElement;
    if (target != null && !targets.contains(target)) {
      targets.add(target);
    }
  }
}
