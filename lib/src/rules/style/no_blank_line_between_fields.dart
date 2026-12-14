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
import 'package:fiber_lint/src/analysis/layout/blank_line_between.dart';

/// A warning on a blank line between two fields of a class, or two values
/// of an enum, that no comment separates: written one after the other,
/// they read as one list.
///
/// Bad, then good:
///
/// ```dart
/// enum SettingsEvent {
///   sync(AnalytikaId('sync')),
///
///   offline(AnalytikaId('sync_offline'));
/// }
///
/// enum SettingsEvent {
///   sync(AnalytikaId('sync')),
///   offline(AnalytikaId('sync_offline'));
/// }
/// ```
///
/// A field or a value with a comment above it keeps its blank line, and so
/// does the line between the last field and the constructor.
final class NoBlankLineBetweenFields extends AnalysisRule {
  /// The diagnostic: `{0}` is `field` or `value`.
  static const LintCode code = LintCode(
    'no_blank_line_between_fields',
    'A blank line separates this {0} from the one above it.',
    correctionMessage:
        'Remove the blank line: the {0}s of a type stay together, and a '
        'comment is what sets one apart.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  NoBlankLineBetweenFields()
    : super(
        name: 'no_blank_line_between_fields',
        description:
            'The fields of a class and the values of an enum are written '
            'without blank lines between them.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addFieldDeclaration(this, visitor)
      ..addEnumConstantDeclaration(this, visitor);
  }
}

/// Reports the blank lines that break [NoBlankLineBetweenFields].
final class _Visitor extends SimpleAstVisitor<void> {
  final NoBlankLineBetweenFields rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitFieldDeclaration(FieldDeclaration node) => _check(node: node, kind: 'field');

  @override
  void visitEnumConstantDeclaration(EnumConstantDeclaration node) => _check(node: node, kind: 'value');

  void _check({required AnnotatedNode node, required String kind}) {
    if (context.currentUnit?.file.path.endsWith('.g.dart') ?? false) return;
    final blank = BlankLineBetween.above(node);
    if (blank == null) return;
    rule.reportAtToken(blank.next, arguments: <Object>[kind]);
  }
}
