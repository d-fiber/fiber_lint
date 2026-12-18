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
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

/// A warning on a record: a record has no name, so a value that holds
/// several values is a dedicated model, a final class with named fields.
///
/// A model says what it holds where it is declared, where it is built and
/// where it is read, and it can take documentation, methods and equality
/// of its own.
///
/// Bad, then good:
///
/// ```dart
/// (int, String) firstTask() => (1, 'Write the plan');
/// final (id, title) = firstTask();
///
/// final class TaskSummary {
///   final int id;
///   final String title;
///
///   const TaskSummary({required this.id, required this.title});
/// }
///
/// TaskSummary firstTask() => const TaskSummary(id: 1, title: 'Write the plan');
/// final summary = firstTask();
/// ```
///
/// Reported:
///
/// - a record type, as `(int, String)` or `({int count, String name})`,
///   for a return, a parameter, a field, a variable, a type argument or a
///   `typedef`, and the use of a `typedef` of another package that names
///   one;
/// - a record literal, as `(1, 'a')` or `(count: 1)`;
/// - a record pattern, as `final (a, b) = pair;` or `case (x, y)`;
/// - a call or a getter of another package whose value holds a record, as
///   `tasks.indexed` (an `Iterable<(int, Task)>`), where it is used; the
///   declaration of the other package is not.
///
/// A record inside another one is reported once, with the outer one. The
/// generated `*.g.dart` files are left alone. The rule has no quick fix:
/// the model needs a name and a home, which only its author can give.
final class NoRecords extends AnalysisRule {
  /// The diagnostic: `{0}` is what holds the record.
  static const LintCode code = LintCode(
    'no_records',
    'This {0} is a record, and a record has no name.',
    correctionMessage: 'Create a dedicated model: a final class with named fields.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  NoRecords() : super(name: 'no_records', description: 'A record has no name: write a dedicated model instead.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addRecordTypeAnnotation(this, visitor)
      ..addRecordLiteral(this, visitor)
      ..addRecordPattern(this, visitor)
      ..addNamedType(this, visitor)
      ..addMethodInvocation(this, visitor)
      ..addFunctionExpressionInvocation(this, visitor)
      ..addPropertyAccess(this, visitor)
      ..addPrefixedIdentifier(this, visitor);
  }
}

/// Reports the records that break [NoRecords].
final class _Visitor extends SimpleAstVisitor<void> {
  final NoRecords rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  bool get _isGenerated => (context.currentUnit?.file.path ?? '').endsWith('.g.dart');

  @override
  void visitRecordTypeAnnotation(RecordTypeAnnotation node) {
    if (_isGenerated || node.parent?.thisOrAncestorOfType<RecordTypeAnnotation>() != null) return;
    rule.reportAtNode(node, arguments: const <Object>['type']);
  }

  @override
  void visitRecordLiteral(RecordLiteral node) {
    if (_isGenerated || node.parent?.thisOrAncestorOfType<RecordLiteral>() != null) return;
    rule.reportAtNode(node, arguments: const <Object>['value']);
  }

  @override
  void visitRecordPattern(RecordPattern node) {
    if (_isGenerated || node.parent?.thisOrAncestorOfType<RecordPattern>() != null) return;
    rule.reportAtNode(node, arguments: const <Object>['pattern']);
  }

  @override
  void visitNamedType(NamedType node) {
    final alias = node.element;
    if (_isGenerated || alias is! TypeAliasElement || !_holdsRecord(alias.aliasedType) || _isOwn(alias)) return;
    rule.reportAtNode(node, arguments: const <Object>['type']);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) =>
      _checkUse(node: node, element: node.methodName.element, target: node.realTarget);

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) =>
      _checkUse(node: node, element: node.element, target: null);

  @override
  void visitPropertyAccess(PropertyAccess node) =>
      _checkUse(node: node, element: node.propertyName.element, target: node.realTarget);

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) =>
      _checkUse(node: node, element: node.identifier.element, target: node.prefix);

  /// Reports [node] when it reads a record from [element] of another
  /// package, whose declaration holds the record, out of a [target] that
  /// holds none: a record already in the target is reported where it comes
  /// from, and one that a generic function only passes along, as
  /// `tasks.map((task) => (task, 1))`, where it is written.
  void _checkUse({required Expression node, required Element? element, required Expression? target}) {
    if (_isGenerated || element == null || _isOwn(element)) return;
    final declared = switch (element) {
      ExecutableElement(:final returnType) => returnType,
      VariableElement(:final type) => type,
      _ => null,
    };
    final type = node.staticType;
    if (declared == null || !_holdsRecord(declared) || type == null || !_holdsRecord(type)) return;
    final targetType = target?.staticType;
    if (targetType != null && _holdsRecord(targetType)) return;
    rule.reportAtNode(node, arguments: const <Object>['value']);
  }

  /// Whether [element] is declared in the package of the file analyzed.
  bool _isOwn(Element element) {
    final library = element.library;
    final package = context.package;
    if (library == null) return false;
    if (package == null) return library == context.libraryElement;
    return package.contains(library.firstFragment.source);
  }

  /// Whether [type] is a record, or holds one as a type argument, a
  /// parameter or a return type.
  static bool _holdsRecord(DartType type) => switch (type) {
    RecordType() => true,
    InterfaceType(:final typeArguments) => typeArguments.any(_holdsRecord),
    FunctionType(:final returnType, :final formalParameters) =>
      _holdsRecord(returnType) || formalParameters.any((parameter) => _holdsRecord(parameter.type)),
    _ => false,
  };
}
