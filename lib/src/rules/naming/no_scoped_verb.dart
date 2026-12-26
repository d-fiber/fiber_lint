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
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_lint/src/analysis/members/inherited_member.dart';
import 'package:fiber_lint/src/analysis/names/boolean_declaration.dart';
import 'package:fiber_lint/src/analysis/names/name_words.dart';
import 'package:fiber_lint/src/analysis/names/operation_verbs.dart';
import 'package:fiber_lint/src/base/rule/code_rule.dart';
import 'package:fiber_lint/src/base/rule/rule_visitor.dart';

/// A warning on a method or a function whose name holds what it works on
/// next to what it does, as `deleteAll`, `findById` or `countInState`:
/// the scope is a selector, and the name only the operation.
///
/// A name that holds both grows one method per pair, `getAll`, `watchAll`,
/// `deleteAll`, where a selector and an operation combine: `all.get()`,
/// `all.stream()`, `all.delete()`.
///
/// Bad, then good:
///
/// ```dart
/// void deleteAll();
/// Task? findById(TaskId id);
/// int countInState(TaskState state);
/// void releaseAll(List<Release> releases);
///
/// tasks.all.delete();
/// tasks.key(id).get();
/// tasks.state(state).count();
/// void release(List<Release> releases);
/// ```
///
/// Three shapes are read, on the methods (not the getters, setters and
/// operators) and the top-level functions, the leading `_` left out:
///
/// - a verb then `All`, `Each` or `Many`, as `deleteAll`, `saveEach` or
///   `getMany`;
/// - an operation verb then `By` and a word, as `findById` or
///   `upsertByEmail`; the verbs are those of [operationVerbs];
/// - `get`, `delete`, `remove`, `count`, `clear`, `exists`, `read`, `find`,
///   `save`, `set`, `stream`, `update`, `upsert` or `insert`, then `In`,
///   `Of`, `For`, `With`, `From` or `On` and a word, or `Before` or `After`,
///   as `countInState`, `readFromCache` or `deleteBefore`.
///
/// Not reported:
///
/// - a member that overrides another one: its name is reported where it is
///   declared, or imposed by another package;
/// - a member of a class that is, or is named after, a `List`, a `Set`, a
///   `Map`, a `String` or an `Iterable` of `dart:core`, with or without
///   `OrNull` or `Nullable` after it, as `ObservableString` and
///   `ObservableStringOrNull`, or of an extension on one, named as the
///   member it mirrors: `addAll`, `insertAll`, `removeAll`,
///   `retainAll`, `replaceAll`, `setAll`, `forEach`, `putIfAbsent`,
///   `updateAll` and `containsAll`;
/// - the words of a query language: `groupBy`, `orderBy`, `sortBy`,
///   `sortedBy`, `sortedByDescending`, `orderByKey`, `orderByValue`,
///   `groupByTime`, `hasAll` and `containsAll`;
/// - the tests of `test_reflective_loader`, named `test_` and what they
///   check, as `test_deleteAll`;
/// - the files of a Pigeon input, and the generated files;
/// - a getter or a field, as `routesByPath`: a noun, not an operation.
///
/// The rule is off until a package turns it on, under the `diagnostics:` of
/// the plugin in its `analysis_options.yaml`.
final class NoScopedVerb extends CodeRule {
  /// The diagnostic: `{0}` is the name, `{1}` what to do.
  static const LintCode code = LintCode(
    'no_scoped_verb',
    "'{0}' puts what it works on in its name.",
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The names of the members of the collections of `dart:core` that a
  /// class mirrors.
  static const List<String> collectionMembers = <String>[
    'addAll',
    'insertAll',
    'removeAll',
    'retainAll',
    'replaceAll',
    'setAll',
    'forEach',
    'putIfAbsent',
    'updateAll',
    'containsAll',
  ];

  /// The words of a query language, kept as they are.
  static const List<String> queryWords = <String>[
    'groupBy',
    'orderBy',
    'sortBy',
    'sortedBy',
    'sortedByDescending',
    'orderByKey',
    'orderByValue',
    'groupByTime',
    'hasAll',
    'containsAll',
  ];

  /// The collections of `dart:core` whose members a class mirrors.
  static const List<String> collections = <String>['List', 'Set', 'Map', 'String', 'Iterable'];

  /// The words after the name of a collection in the name of a class that
  /// holds a collection or `null`, as `ObservableStringOrNull`.
  static const List<String> nullableSuffixes = <String>['OrNull', 'Nullable'];

  /// The prefix of the tests of `test_reflective_loader`.
  static const String testPrefix = 'test_';

  /// A verb then `All`, `Each` or `Many`.
  static final RegExp _scope = RegExp(r'^([a-z]+)(All|Each|Many)$');

  /// A verb then `By` and a word.
  static final RegExp _by = RegExp(r'^([a-z]+)By([A-Z].*)$');

  /// An operation verb then a preposition and a word.
  static final RegExp _preposition = RegExp(
    '^(get|delete|remove|count|clear|exists|read|find|save|set|stream|update|upsert|insert)'
    r'(In|Of|For|With|From|Before|After|On)([A-Z].*)?$',
  );

  /// The rule, as the plugins register it.
  NoScopedVerb() : super(code: code, description: 'A method is named after its operation, its scope is a selector.');

  /// What to do with [name], the `{1}` of [code], or `null` when [name] is
  /// not scoped.
  static String? correction(String name) {
    final scope = _scope.firstMatch(name);
    if (scope != null) {
      final verb = scope[1] ?? '';
      return "Write 'all.$verb()' on the class that holds the items, or '$verb(items)' with a List parameter.";
    }
    final by = _by.firstMatch(name);
    final verb = by?[1] ?? '';
    if (by != null && operationVerbs.containsKey(verb)) {
      return _selector(selector: _lowerFirst(by[2] ?? ''), verb: verb);
    }
    final preposition = _preposition.firstMatch(name);
    final word = preposition?[2] ?? '';
    final isRange = word == 'Before' || word == 'After';
    final rest = preposition?[3];
    if (preposition == null || (rest == null && !isRange)) return null;
    final selector = isRange ? word.toLowerCase() : _lowerFirst(rest ?? '');
    return _selector(selector: selector, verb: preposition[1] ?? '');
  }

  static String _selector({required String selector, required String verb}) =>
      "Select with '$selector(value)', then call '${operationOf(verb)}()'.";

  static String _lowerFirst(String word) => word.isEmpty ? word : '${word[0].toLowerCase()}${word.substring(1)}';

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addMethodDeclaration(this, visitor)
      ..addFunctionDeclaration(this, visitor);
  }
}

/// Reports the methods and functions that break [NoScopedVerb].
final class _Visitor extends RuleVisitor<NoScopedVerb> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (node.isGetter || node.isSetter || node.isOperator) return;
    final element = node.declaredFragment?.element;
    if (overridesInherited(element)) return;
    if (NoScopedVerb.collectionMembers.contains(node.name.lexeme) && _mirrorsCollection(node.parent?.parent)) return;
    _check(node.name);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (node.isGetter || node.isSetter || node.parent is! CompilationUnit) return;
    _check(node.name);
  }

  void _check(Token name) {
    final unit = context.currentUnit;
    final declared = name.lexeme;
    final isTest = declared.startsWith(NoScopedVerb.testPrefix);
    if (unit == null || isGenerated || isPigeonInput(unit.unit) || isTest) return;
    final bare = bareName(declared);
    if (NoScopedVerb.queryWords.contains(bare)) return;
    final correction = NoScopedVerb.correction(bare);
    if (correction == null) return;
    rule.reportAtToken(name, arguments: <Object>[declared, correction]);
  }

  /// Whether [declaration], the class or extension of a member, is or is
  /// named after a collection of `dart:core`, or extends one.
  static bool _mirrorsCollection(AstNode? declaration) {
    final element = switch (declaration) {
      ClassDeclaration() => declaration.declaredFragment?.element,
      MixinDeclaration() => declaration.declaredFragment?.element,
      ExtensionTypeDeclaration() => declaration.declaredFragment?.element,
      _ => null,
    };
    if (declaration is ExtensionDeclaration) {
      final extended = declaration.declaredFragment?.element.extendedType;
      return extended is InterfaceType && _isCollection(extended);
    }
    if (element == null) return false;
    return _isNamedAfterCollection(element.name ?? '') || element.allSupertypes.any(_isCollection);
  }

  /// Whether [name] ends with the name of a collection of `dart:core`, or
  /// with that name then one of [NoScopedVerb.nullableSuffixes].
  static bool _isNamedAfterCollection(String name) {
    final suffix = NoScopedVerb.nullableSuffixes.where(name.endsWith).firstOrNull ?? '';
    final held = name.substring(0, name.length - suffix.length);
    return NoScopedVerb.collections.any(held.endsWith);
  }

  static bool _isCollection(InterfaceType type) {
    final element = type.element;
    return element.library.isDartCore && NoScopedVerb.collections.contains(element.name);
  }
}
