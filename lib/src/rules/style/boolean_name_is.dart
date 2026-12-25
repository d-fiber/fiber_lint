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
import 'package:fiber_lint/src/analysis/names/boolean_declaration.dart';
import 'package:fiber_lint/src/analysis/names/boolean_name.dart';
import 'package:fiber_lint/src/base/rule/code_rule.dart';
import 'package:fiber_lint/src/base/rule/rule_visitor.dart';

/// A warning on a boolean whose name does not start with `is`, or says what
/// does not hold: a boolean is named `is` and what holds, in the
/// affirmative, as `isEnabled` or `isReachable`.
///
/// The name then reads as a question whose answer is the value, at the
/// declaration and where it is read, `if (isEnabled)`, and a negation is
/// written once, with `!`, rather than hidden in a name that `!` would turn
/// into a double negative.
///
/// Bad, then good:
///
/// ```dart
/// final bool enabled;
/// bool get isNotReady => tasks.isEmpty;
///
/// final bool isEnabled;
/// bool get isReady => tasks.isNotEmpty;
/// ```
///
/// Every value is read: a field, a top-level or local variable, a getter
/// and a parameter, of type `bool` or `bool?`, or holding a boolean that
/// changes, as `Observable<bool>`, `ValueNotifier<bool>` or `Stream<bool>`.
/// A function or a method that takes parameters asks a question or does
/// something, as `contains(task)` or `shouldRepaint(old)`, and keeps its
/// verb.
///
/// A name chosen elsewhere is left alone: a member that overrides another
/// one, and its parameters, since the overridden member is reported where it
/// is declared; an `external` member; the parameter of a setter or of a
/// closure whose type the call gives, as `onChanged: (value) {}`; the
/// classes of a Pigeon file; the fields of a `@Json` model, a `@Table`, a
/// `@DatabaseView` or a `@Job`, whose names are the keys of the data they
/// write; the generated files.
///
/// The words that negate are `Not`, `Non` and `No` right after `is`, and the
/// negative adjectives of [BooleanName.opposites], as `isDisabled`;
/// `isNotEmpty`, the name Dart gives to the question, stays. The quick
/// fix puts `is` first, as `isEnabled` for `enabled`, in the declaration and
/// in its uses in the same file; a use in another file is renamed with the
/// rename of the editor. A negative name has no quick fix: its reads are
/// negated by hand.
final class BooleanNameIs extends CodeRule {
  /// The diagnostic: `{0}` is the name, `{1}` what to do.
  static const LintCode code = LintCode(
    'boolean_name_is',
    "The boolean '{0}' is not named with 'is' in the affirmative.",
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  BooleanNameIs() : super(code: code, description: "A boolean is named with 'is' in the affirmative, as 'isEnabled'.");

  /// What to do with the boolean [name], the `{1}` of [code].
  static String correction(BooleanName name) {
    final suggestion = name.suggestion;
    if (name.isModal) {
      return "Name it with 'is' first, in other words than '${name.name}', such as 'isRetryAllowed' for 'canRetry'.";
    }
    if (!name.isNegative && suggestion == null) {
      return r"Name it with 'is' first, in camel case with no '$' or '_' inside, such as 'isEnabled'.";
    }
    if (!name.isNegative) {
      return "Name it with 'is' first, such as '$suggestion', and rename its uses in other files with your editor.";
    }
    if (suggestion == null) return 'Name it in the affirmative, and negate it where it is read.';
    return "Name it in the affirmative, such as '$suggestion', and negate it where it is read.";
  }

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addVariableDeclaration(this, visitor)
      ..addDeclaredIdentifier(this, visitor)
      ..addDeclaredVariablePattern(this, visitor)
      ..addRegularFormalParameter(this, visitor)
      ..addMethodDeclaration(this, visitor)
      ..addFunctionDeclaration(this, visitor);
  }
}

/// Reports the declarations that break [BooleanNameIs].
final class _Visitor extends RuleVisitor<BooleanNameIs> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitVariableDeclaration(VariableDeclaration node) => _check(node);

  @override
  void visitDeclaredIdentifier(DeclaredIdentifier node) => _check(node);

  @override
  void visitDeclaredVariablePattern(DeclaredVariablePattern node) => _check(node);

  @override
  void visitRegularFormalParameter(RegularFormalParameter node) => _check(node);

  @override
  void visitMethodDeclaration(MethodDeclaration node) => _check(node);

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) => _check(node);

  void _check(AstNode node) {
    final unit = context.currentUnit;
    if (unit == null || isGeneratedUnit(context) || isPigeonInput(unit.unit)) return;
    final name = misnamedBoolean(node);
    if (name == null) return;
    rule.reportAtToken(name, arguments: <Object>[name.lexeme, BooleanNameIs.correction(BooleanName(name.lexeme))]);
  }
}
