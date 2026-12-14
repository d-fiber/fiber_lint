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
import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

/// A warning on a parameter of a callback that the callback never reads:
/// it is named `_`.
///
/// The callback then says at once what it uses. `_` can be written several
/// times in one list, so every unused parameter takes it.
///
/// Bad, then good:
///
/// ```dart
/// builder: (context, provider, child) {
///   return Text(provider.state.title);
/// },
/// onChanged: (value) => provider.refresh(),
///
/// builder: (_, provider, _) {
///   return Text(provider.state.title);
/// },
/// onChanged: (_) => provider.refresh(),
/// ```
///
/// A name that only starts with `_`, such as `_context`, is reported too.
/// A named parameter, whose name is part of the call, is left alone, and
/// so are the generated files and the libraries written in a version of
/// Dart without wildcards. The quick fix writes `_`, and the fix command writes
/// it everywhere.
final class UnusedCallbackParameter extends AnalysisRule {
  /// The diagnostic: `{0}` is the parameter.
  static const LintCode code = LintCode(
    'unused_callback_parameter',
    "The callback never reads '{0}'.",
    correctionMessage: "Name it '_'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The name of a parameter the callback does not read.
  static const String wildcard = '_';

  /// The rule, as the plugins register it.
  UnusedCallbackParameter()
    : super(name: 'unused_callback_parameter', description: "A parameter a callback never reads is named '_'.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    if (!context.isFeatureEnabled(Feature.wildcard_variables)) return;
    registry.addFunctionExpression(this, _Visitor(rule: this, context: context));
  }
}

/// Reports the parameters that break [UnusedCallbackParameter].
final class _Visitor extends SimpleAstVisitor<void> {
  final UnusedCallbackParameter rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitFunctionExpression(FunctionExpression node) {
    final parameters = node.parameters?.parameters;
    final path = context.currentUnit?.file.path ?? '';
    if (node.parent is FunctionDeclaration || parameters == null || path.endsWith('.g.dart')) {
      return;
    }
    final read = _ReadElements();
    node.body.accept(read);
    for (final parameter in parameters) {
      final name = parameter.name;
      final element = parameter.declaredFragment?.element;
      if (name == null ||
          element == null ||
          parameter.isNamed ||
          name.lexeme == UnusedCallbackParameter.wildcard ||
          read.elements.contains(element)) {
        continue;
      }
      rule.reportAtToken(name, arguments: <Object>[name.lexeme]);
    }
  }
}

/// The elements a body reads.
final class _ReadElements extends RecursiveAstVisitor<void> {
  final Set<Element> elements = <Element>{};

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (element != null) {
      elements.add(element);
    }
    super.visitSimpleIdentifier(node);
  }
}
