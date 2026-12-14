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
import 'package:analyzer/dart/element/type_system.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_lint/src/analysis/functions/arrow_body.dart';

/// A warning on a function, a method or a callback whose block does only one
/// thing: it is written with `=>`.
///
/// One line says at once that the function only forwards a call, and an
/// `async` body that only awaits one future returns that future instead.
///
/// Bad, then good:
///
/// ```dart
/// Future<void> refresh() async {
///   await load();
/// }
///
/// Button(onPressed: () {
///   save();
/// });
///
/// Future<void> refresh() => load();
///
/// Button(onPressed: () => save());
/// ```
///
/// A block with a comment is left alone, and so is a body that returns a
/// Flutter widget, which the app writes in a block with `return`, and a
/// generated file. The quick
/// fix rewrites the body,
/// and the fix command rewrites every body of a project.
final class PreferArrowBody extends AnalysisRule {
  /// The diagnostic: `{0}` is the new body.
  static const LintCode code = LintCode(
    'prefer_arrow_body',
    'This body does only one thing, so it is written with =>.',
    correctionMessage: "Replace the block with '{0}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  PreferArrowBody()
    : super(
        name: 'prefer_arrow_body',
        description:
            'A function, a method or a callback that does only one thing is '
            'written with =>.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addFunctionExpression(this, visitor)
      ..addMethodDeclaration(this, visitor);
  }
}

/// The longest new body the message repeats whole.
const int _shownLength = 40;

/// The line breaks and indentation the message writes as one space.
final RegExp _spaces = RegExp(r'\s+');

/// Reports the bodies that break [PreferArrowBody].
final class _Visitor extends SimpleAstVisitor<void> {
  final PreferArrowBody rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  TypeSystem get _typeSystem => context.typeSystem;

  @override
  void visitFunctionExpression(FunctionExpression node) => _check(node.body);

  @override
  void visitMethodDeclaration(MethodDeclaration node) => _check(node.body);

  void _check(FunctionBody body) {
    if ((context.currentUnit?.file.path ?? '').endsWith('.g.dart')) return;
    final arrow = ArrowBody.of(body: body, typeSystem: _typeSystem);
    if (arrow == null) return;
    final content = context.currentUnit?.content;
    final shown = content == null ? '=> ...' : arrow.replacement(content).replaceAll(_spaces, ' ');
    rule.reportAtNode(
      body,
      arguments: <Object>[if (shown.length > _shownLength) '${shown.substring(0, _shownLength)}...' else shown],
    );
  }
}
