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
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fiber_lint/src/analysis/library/generated_file.dart';

/// The visitor a rule registers for the nodes it checks: it holds the rule
/// that reports and the context of the file being checked.
///
/// ```dart
/// final class _Visitor extends RuleVisitor<FieldsFirst> {
///   _Visitor({required super.rule, required super.context});
///
///   @override
///   void visitFieldDeclaration(FieldDeclaration node) {
///     if (isGenerated) return;
///     rule.reportAtNode(node);
///   }
/// }
/// ```
abstract class RuleVisitor<R extends AnalysisRule> extends SimpleAstVisitor<void> {
  /// The rule that reports what this visitor finds.
  final R rule;

  /// The file being checked, its package and its library.
  final RuleContext context;

  /// The visitor of [rule] in [context].
  RuleVisitor({required this.rule, required this.context});

  /// The path of the file being checked, empty when there is none.
  String get path => context.currentUnit?.file.path ?? '';

  /// Whether the file being checked is written by a generator, by its name
  /// or by the header at its top.
  bool get isGenerated => isGeneratedUnit(context);
}
