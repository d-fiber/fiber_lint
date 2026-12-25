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
import 'package:fiber_lint/src/analysis/comments/ignore_comment.dart';

/// A warning on an `// ignore:` or `// ignore_for_file:` comment that
/// silences a rule of Fiber: the rules hold the architecture of the
/// project, so what they report is fixed, never hidden.
///
/// Bad, then good:
///
/// ```dart
/// // ignore: fiber_lint/prefer_arrow_body
/// int twice(int value) {
///   return value * 2;
/// }
///
/// int twice(int value) => value * 2;
/// ```
///
/// Each code of the comment that names a Fiber plugin, a plugin whose name
/// starts with `fiber` and ends with `_lint` or `_lints`, as `fiber_lint`
/// or `fiber_app_lints`, is reported, and so
/// is `type=lint`, which silences every lint rule at once. The codes of
/// Dart itself, as `// ignore: unused_element`, stay: they never silence a
/// rule of a plugin. Generated `*.g.dart` files are not checked.
final class NoFiberIgnore extends AnalysisRule {
  /// The diagnostic: `{0}` is the code as written in the comment.
  static const LintCode code = LintCode(
    'no_fiber_ignore',
    "'{0}' silences a Fiber rule.",
    correctionMessage: 'Fix the code the rule reports instead of ignoring it.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The plugins of Fiber, whose names start with `fiber` and end with
  /// `_lint` or `_lints`, as `fiber_lint` and `fiber_app_lints`.
  static final RegExp _fiberPlugin = RegExp(r'^fiber(?:_\w+)?_lints?$', caseSensitive: false);

  /// The rule, as the plugin registers it.
  NoFiberIgnore()
    : super(name: 'no_fiber_ignore', description: 'An ignore comment never silences a rule of the Fiber plugins.');

  @override
  LintCode get diagnosticCode => code;

  /// Whether [code] silences a rule of a Fiber plugin.
  static bool silencesFiber(IgnoredCode code) {
    if (code.isType) return code.name.toLowerCase() == 'lint';
    final plugin = code.plugin;
    return plugin != null && _fiberPlugin.hasMatch(plugin);
  }

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    registry.addCompilationUnit(this, _Visitor(rule: this, context: context));
  }
}

/// Reports the codes that break [NoFiberIgnore].
final class _Visitor extends SimpleAstVisitor<void> {
  final NoFiberIgnore rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if ((context.currentUnit?.file.path ?? '').endsWith('.g.dart')) return;
    for (final comment in IgnoreComment.allIn(node)) {
      for (final code in comment.codes) {
        if (!NoFiberIgnore.silencesFiber(code)) continue;
        rule.reportAtOffset(code.offset, code.text.length, arguments: <Object>[code.text]);
      }
    }
  }
}
