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
import 'package:analyzer/analysis_rule/rule_state.dart';
import 'package:analyzer/error/error.dart';

/// A rule that reports one diagnostic, and takes its name from it: the
/// name a project writes under `diagnostics:` or in an `// ignore:` is
/// always the code the rule reports.
///
/// ```dart
/// final class FieldsFirst extends CodeRule {
///   static const LintCode code = LintCode('fields_first', "'{0}' is a field...");
///
///   FieldsFirst() : super(code: code, description: 'The fields of a class come first.');
///
///   @override
///   void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
///       registry.addFieldDeclaration(this, _Visitor(rule: this, context: context));
/// }
/// ```
abstract class CodeRule extends AnalysisRule {
  @override
  final LintCode diagnosticCode;

  /// The rule reporting [code], named after it.
  CodeRule({required LintCode code, required super.description, super.state = const RuleState.stable()})
    : diagnosticCode = code,
      super(name: code.lowerCaseName);
}
