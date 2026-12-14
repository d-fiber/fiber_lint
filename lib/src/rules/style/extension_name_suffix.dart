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

/// A warning on a public extension whose name does not end with
/// `Extension`.
///
/// The name then tells, where it is imported or shown in a hover, that it
/// adds members to another type, and reads with the type it extends.
///
/// Bad, then good:
///
/// ```dart
/// extension AddTaskStateGetters on AddTaskState { ... }
///
/// extension AddTaskStateExtension on AddTaskState { ... }
/// ```
///
/// A private extension, one without a name, or one in a generated file is
/// not reported. A quick fix adds `Extension` to the name, there and where
/// the file uses it.
final class ExtensionNameSuffix extends AnalysisRule {
  /// The diagnostic: `{0}` is the extension.
  static const LintCode code = LintCode(
    'extension_name_suffix',
    "The extension '{0}' does not end with 'Extension'.",
    correctionMessage: "Name it '{0}Extension'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The end of the name of a public extension.
  static const String suffix = 'Extension';

  /// The rule, as the plugins register it.
  ExtensionNameSuffix()
    : super(name: 'extension_name_suffix', description: "A public extension is named '<Name>Extension'.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    registry.addExtensionDeclaration(this, _Visitor(rule: this, context: context));
  }
}

/// Reports the extensions that break [ExtensionNameSuffix].
final class _Visitor extends SimpleAstVisitor<void> {
  final ExtensionNameSuffix rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitExtensionDeclaration(ExtensionDeclaration node) {
    final name = node.name;
    final path = context.currentUnit?.file.path ?? '';
    if (name == null ||
        path.endsWith('.g.dart') ||
        name.lexeme.startsWith('_') ||
        name.lexeme.endsWith(ExtensionNameSuffix.suffix)) {
      return;
    }
    rule.reportAtToken(name, arguments: <Object>[name.lexeme]);
  }
}
