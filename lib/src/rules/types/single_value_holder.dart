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

/// A warning on an enum with one value, or a class that only holds one
/// constant: the value is written where it is read, without a type around
/// it.
///
/// An enum, or a class of constants, groups values that go together, so it
/// starts at two. Around a single value, it is one more name to follow
/// before reaching what the code uses.
///
/// Bad, then good:
///
/// ```dart
/// enum AddTaskAction {
///   save(EventId('save_task'));
///
///   final EventId eventId;
///
///   const AddTaskAction(this.eventId);
/// }
/// events.tapped(AddTaskAction.save.eventId);
///
/// events.tapped(const EventId('save_task'));
/// ```
///
/// A class counts as a holder when it has nothing but one field with its
/// value, static or final, and constructors without parameters, such as
/// `class Keys { static const String example = 'test'; }`. An enum or a
/// class that extends, mixes in or implements a type, or carries an
/// annotation, plays a part in the types of the code and is left alone.
final class SingleValueHolder extends AnalysisRule {
  /// The diagnostic: `{0}` is the type, `{1}` its value.
  static const LintCode code = LintCode(
    'single_value_holder',
    "'{0}' holds one value, {1}.",
    correctionMessage:
        "Write the value where {1} is read and remove '{0}': an enum or a "
        'class of constants starts at two values.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  SingleValueHolder()
    : super(name: 'single_value_holder', description: 'An enum or a class of constants holds two values or more.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    if ((context.currentUnit?.file.path ?? '').endsWith('.g.dart')) return;
    final visitor = _Visitor(this);
    registry
      ..addEnumDeclaration(this, visitor)
      ..addClassDeclaration(this, visitor);
  }
}

/// Reports the types that break [SingleValueHolder].
final class _Visitor extends SimpleAstVisitor<void> {
  final SingleValueHolder rule;

  _Visitor(this.rule);

  @override
  void visitEnumDeclaration(EnumDeclaration node) {
    final constants = node.body.constants;
    if (constants.length != 1 || node.implementsClause != null || node.withClause != null || node.metadata.isNotEmpty) {
      return;
    }
    final name = node.namePart.typeName;
    rule.reportAtToken(name, arguments: <Object>[name.lexeme, '${name.lexeme}.${constants.first.name.lexeme}']);
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final namePart = node.namePart;
    if (namePart is! NameWithTypeParameters ||
        namePart.typeParameters != null ||
        node.extendsClause != null ||
        node.withClause != null ||
        node.implementsClause != null ||
        node.metadata.isNotEmpty) {
      return;
    }
    final values = <VariableDeclaration>[];
    for (final member in node.body.members) {
      switch (member) {
        case FieldDeclaration(:final fields, :final isStatic) when isStatic || fields.isFinal || fields.isConst:
          values.addAll(fields.variables);
        case ConstructorDeclaration(:final parameters) when parameters.parameters.isEmpty:
          continue;
        default:
          return;
      }
    }
    if (values.length != 1 || values.first.initializer == null) return;
    final name = namePart.typeName;
    rule.reportAtToken(name, arguments: <Object>[name.lexeme, '${name.lexeme}.${values.first.name.lexeme}']);
  }
}
