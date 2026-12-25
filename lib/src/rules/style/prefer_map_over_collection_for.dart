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
import 'package:fiber_lint/src/analysis/control/collection_for.dart';

/// A warning on a list or a set literal that only maps each element of an
/// iterable: it is written with `map`, in the UI, the providers and the
/// services alike.
///
/// `map` says at once that each element gives one value, where a `for`
/// inside a literal could also filter, spread or nest, and has to be read
/// through to know it.
///
/// Bad, then good:
///
/// ```dart
/// _downloads.value = <Download>[
///   for (final download in _downloads.value) _isRunning(download) ? download.paused() : download,
/// ];
///
/// _downloads.value = _downloads.value.map((download) => _isRunning(download) ? download.paused() : download).toList();
/// ```
///
/// Only a literal whose one element is `for (final x in iterable) value` is
/// reported: one with an `if`, a spread, a nested `for`, another element,
/// or an `await`, is left alone, and so is a loop whose variable declares a
/// type the elements do not have, as `for (final String name in values)`
/// over a `List<dynamic>`, which casts each element where `map` would not. A set literal is written
/// with `.toSet()`.
///
/// The quick fix writes the `map`, with its type argument only when the
/// values would otherwise give another type than the literal, as
/// `.map<Object>((task) => task.title).toList()` for an `<Object>[...]`.
final class PreferMapOverCollectionFor extends AnalysisRule {
  /// The diagnostic: `{0}` is `toList` or `toSet`.
  static const LintCode code = LintCode(
    'prefer_map_over_collection_for',
    'This literal only maps each element with a for.',
    correctionMessage: 'Write it with map, such as tasks.map((task) => task.title).{0}().',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  PreferMapOverCollectionFor()
    : super(
        name: 'prefer_map_over_collection_for',
        description: 'A literal that only maps each element is written with map.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addListLiteral(this, visitor)
      ..addSetOrMapLiteral(this, visitor);
  }
}

/// Reports the literals that break [PreferMapOverCollectionFor].
final class _Visitor extends SimpleAstVisitor<void> {
  final PreferMapOverCollectionFor rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitListLiteral(ListLiteral node) => _check(node);

  @override
  void visitSetOrMapLiteral(SetOrMapLiteral node) => _check(node);

  void _check(TypedLiteral node) {
    if ((context.currentUnit?.file.path ?? '').endsWith('.g.dart')) return;
    final mapping = CollectionFor.of(node);
    if (mapping == null) return;
    rule.reportAtNode(node, arguments: <Object>[if (mapping.isSet) 'toSet' else 'toList']);
  }
}
