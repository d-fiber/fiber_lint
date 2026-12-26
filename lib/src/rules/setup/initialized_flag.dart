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
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_lint/src/analysis/members/inherited_member.dart';
import 'package:fiber_lint/src/analysis/members/setup.dart';
import 'package:fiber_lint/src/analysis/names/boolean_declaration.dart';
import 'package:fiber_lint/src/base/rule/code_rule.dart';
import 'package:fiber_lint/src/base/rule/rule_visitor.dart';

/// A warning on an `initialize` that returns a value, or whose class has no
/// `Observable<bool> isInitialized`: a class set up by `initialize` says
/// when it is, and `initialize` returns nothing.
///
/// A test or a widget then waits for the setup the same way on every class,
/// `isInitialized.stream`, and the setup has one outcome to read: it
/// completed, or it threw.
///
/// Bad, then good:
///
/// ```dart
/// final class Mailer {
///   Future<bool> initialize(Uri server) async { ... }
/// }
///
/// final class Mailer with Initializable {
///   Future<void> initialize(Uri server) => initializing(() async { ... });
/// }
/// ```
///
/// Read on every class, mixin and extension type that declares a method
/// named `initialize`, static or not:
///
/// - an `initialize` that returns anything but `void`, `Future<void>` or
///   `FutureOr<void>`, as `Future<Mailer>` or `Future<bool>`, is reported;
/// - otherwise the class is reported when neither it, nor a class it
///   extends, implements or mixes in, has a getter or a field named
///   `isInitialized` of type `Observable<bool>`, static when `initialize` is
///   static. `Initializable` of fiber_observable gives it.
///
/// An `initialize` that overrides another one, the files of a Pigeon input
/// and the generated files are left alone.
///
/// The rule is off until a package turns it on, under the `diagnostics:` of
/// the plugin in its `analysis_options.yaml`.
final class InitializedFlag extends CodeRule {
  /// The diagnostic: `{0}` is the class, `{1}` what is wrong and `{2}` what
  /// to do.
  static const LintCode code = LintCode(
    'initialized_flag',
    "'{0}' {1}.",
    correctionMessage: '{2}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  InitializedFlag()
    : super(code: code, description: "A class with 'initialize' exposes 'Observable<bool> isInitialized'.");

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addClassDeclaration(this, visitor)
      ..addMixinDeclaration(this, visitor)
      ..addExtensionTypeDeclaration(this, visitor);
  }
}

/// Reports the classes that break [InitializedFlag].
final class _Visitor extends RuleVisitor<InitializedFlag> {
  static const String _returnsValue = "has an 'initialize' that returns a value";
  static const String _returnNothing =
      "Make 'initialize' return 'void' or 'Future<void>': 'isInitialized' says the setup completed, and a failure "
      'is an error it throws.';
  static const String _lacksFlag = "has 'initialize' but no 'isInitialized'";
  static const String _exposeStaticFlag = "Expose 'static Observable<bool> get isInitialized'.";
  static const String _exposeFlag = "Mix in 'Initializable', or expose 'Observable<bool> get isInitialized'.";

  _Visitor({required super.rule, required super.context});

  @override
  void visitClassDeclaration(ClassDeclaration node) =>
      _check(element: node.declaredFragment?.element, members: node.body.members);

  @override
  void visitMixinDeclaration(MixinDeclaration node) =>
      _check(element: node.declaredFragment?.element, members: node.body.members);

  @override
  void visitExtensionTypeDeclaration(ExtensionTypeDeclaration node) =>
      _check(element: node.declaredFragment?.element, members: node.body.members);

  void _check({required InterfaceElement? element, required List<ClassMember> members}) {
    final unit = context.currentUnit;
    if (element == null || unit == null || isGenerated || isPigeonInput(unit.unit)) return;
    for (final member in members) {
      final method = member is MethodDeclaration ? member.declaredFragment?.element : null;
      if (member is! MethodDeclaration ||
          method == null ||
          member.isGetter ||
          member.isSetter ||
          member.name.lexeme != initializeName ||
          overridesInherited(method)) {
        continue;
      }
      final owner = element.name ?? '';
      if (!_returnsNothing(method.returnType)) {
        rule.reportAtToken(member.name, arguments: <Object>[owner, _returnsValue, _returnNothing]);
      } else if (!_hasFlag(element: element, isStatic: method.isStatic)) {
        final fix = method.isStatic ? _exposeStaticFlag : _exposeFlag;
        rule.reportAtToken(member.name, arguments: <Object>[owner, _lacksFlag, fix]);
      }
    }
  }

  static bool _returnsNothing(DartType type) => awaitedType(type) is VoidType;

  /// Whether [element], or for an instance flag one of its supertypes, has a
  /// getter `isInitialized` of type `Observable<bool>`.
  static bool _hasFlag({required InterfaceElement element, required bool isStatic}) {
    final owners = isStatic
        ? <InterfaceElement>[element]
        : <InterfaceElement>[element, ...element.allSupertypes.map((type) => type.element)];
    return owners.any((owner) {
      final getter = owner.getGetter(isInitializedName);
      return getter != null && getter.isStatic == isStatic && isObservableBoolean(getter.returnType);
    });
  }
}
