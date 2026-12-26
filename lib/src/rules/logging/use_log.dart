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

import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_lint/src/analysis/library/generated_file.dart';
import 'package:fiber_lint/src/analysis/library/package_names.dart';
import 'package:fiber_lint/src/base/rule/code_rule.dart';
import 'package:fiber_lint/src/base/rule/rule_visitor.dart';

/// A warning on `print`, `debugPrint` and `log`, called or passed as in
/// `names.forEach(print)`: a project writes in its logs with log.
///
/// An entry of log has a severity, a tag and data, stays on the device to
/// be read later, and leaves nothing on the console of a release build.
///
/// `log` writes only the messages of the `@Log` groups, typed and
/// generated, in an app and in a service alike.
///
/// Bad, then good:
///
/// ```dart
/// debugPrint('saved');
///
/// log.tasks.saved();
/// ```
///
/// The tests, the generated files and the command line tools of the `bin/`
/// and `tool/` folders of a package, which write to the terminal on
/// purpose, are not reported, nor the files of fiber_log itself: its
/// console sink is what writes the logs to the console, and it reports the
/// failures of the logs with `log` of `dart:developer`, which cannot go
/// through the logs. A file out of any package counts as such a
/// tool when its path holds a `bin` or a `tool` folder.
///
/// Only these three functions are reported: `stdout.write`,
/// `stderr.writeln` and `Zone.print` are left alone, since a command line
/// tool writes its output with them on purpose, and that output is not a
/// log.
final class UseLog extends CodeRule {
  /// The diagnostic: `{0}` is the function called.
  static const LintCode code = LintCode(
    'use_log',
    '{0} writes to the console instead of the logs.',
    correctionMessage:
        'Write it with log: a message of a @Log group, such as '
        'log.tasks.saved().',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  UseLog() : super(code: code, description: 'Logs are written with log, not print.');

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    if (context.isInTestDirectory) return;
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addMethodInvocation(this, visitor)
      ..addFunctionExpressionInvocation(this, visitor)
      ..addSimpleIdentifier(this, visitor);
  }

  /// The package that writes the logs.
  static const String logPackage = 'fiber_log';

  /// Whether [path], the file analyzed, is generated, is a file of
  /// [logPackage], or is in the `bin/` or `tool/` folder at the root of its
  /// package, or in any such folder when the package is unknown.
  static bool _isExempt({required String path, required RuleContext context}) {
    final file = context.currentUnit?.file;
    if (isGeneratedUnit(context)) return true;
    if (file != null && enclosingPackageNames(file).firstOrNull == logPackage) return true;
    final root = context.package?.root;
    if (root == null) return _toolFolder.hasMatch(path);
    final paths = root.provider.pathContext;
    if (!paths.isWithin(root.path, path)) return _toolFolder.hasMatch(path);
    final folder = paths.split(paths.relative(path, from: root.path)).first;
    return folder == 'bin' || folder == 'tool';
  }
}

/// The functions that write to the console, by the library that declares
/// them.
const Map<String, String> _consoleWriters = <String, String>{
  'print': 'dart:core',
  'log': 'dart:developer',
  'debugPrint': 'package:flutter/',
  'debugPrintSynchronously': 'package:flutter/',
  'debugPrintThrottled': 'package:flutter/',
};

/// The folders of the command line tools, anywhere in a path.
final RegExp _toolFolder = RegExp(r'[/\\](bin|tool)[/\\]');

/// Reports the calls and the tear-offs that break [UseLog].
final class _Visitor extends RuleVisitor<UseLog> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitMethodInvocation(MethodInvocation node) => _check(node: node, function: node.methodName);

  /// A call of `debugPrint`, which Flutter declares as a variable.
  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    final function = switch (node.function) {
      final SimpleIdentifier function => function,
      PrefixedIdentifier(:final identifier) => identifier,
      _ => null,
    };
    if (function != null) {
      _check(node: node, function: function);
    }
  }

  /// A reference that is not a call, such as the tear-off in
  /// `names.forEach(print)`.
  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final parent = node.parent;
    final isCalled = switch (parent) {
      MethodInvocation(:final methodName) => identical(methodName, node),
      FunctionExpressionInvocation(:final function) => identical(function, node),
      PrefixedIdentifier(:final identifier, :final parent) =>
        identical(identifier, node) && parent is FunctionExpressionInvocation,
      _ => false,
    };
    if (isCalled || parent is Combinator || node.inSetterContext()) return;
    _check(node: parent is PrefixedIdentifier && identical(parent.identifier, node) ? parent : node, function: node);
  }

  void _check({required AstNode node, required SimpleIdentifier function}) {
    final name = function.name;
    final library = _consoleWriters[name];
    final uri = function.element?.library?.uri.toString() ?? '';
    if (library == null ||
        !uri.startsWith(library) ||
        UseLog._isExempt(path: context.currentUnit?.file.path ?? '', context: context)) {
      return;
    }
    rule.reportAtNode(node, arguments: <Object>[name]);
  }
}
