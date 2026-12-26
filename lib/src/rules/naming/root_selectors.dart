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
import 'package:fiber_lint/src/analysis/names/name_words.dart';
import 'package:fiber_lint/src/analysis/names/operation_verbs.dart';
import 'package:fiber_lint/src/base/rule/code_rule.dart';
import 'package:fiber_lint/src/base/rule/rule_visitor.dart';

/// A warning on a member of a root of data, a DAO, a store, a cache or a
/// book, that reads or writes its entries without a selector, and on a
/// `close` that tears down what `initialize` set up.
///
/// A root reads as `<root>.<selector>.<operation>()`: the selector says
/// which entries (`all`, `key(id)`, `state(s)`, `before(t)`), the
/// operation what to do with them (`get`, `stream`, `count`, `delete`). A
/// member that holds both is one more name per pair.
///
/// Bad, then good:
///
/// ```dart
/// final class TasksDao {
///   Task? find(TaskId id);
///   void deleteRun(RunId run);
///   Stream<List<Task>> watchTasks();
/// }
///
/// final class TasksDao {
///   KeySelection<Task> key(TaskId id); // key(id).get()
///   ListSelection<Task> run(RunId run); // run(run).delete()
///   ListSelection<Task> get all; // all.stream()
/// }
/// ```
///
/// A root is a class whose name ends with `Dao`, `Store`, `Storage`,
/// `Repository`, `Cache`, `CacheClient`, `Entries` or `Book`, or that
/// extends a `Selection`. Its members that are not static and override
/// nothing are reported when:
///
/// - they are named `find`, `lookup`, or start with one of them, as
///   `findByUrl`: write `key(id).get()`, or a selector named after the
///   column, `url(url).get()`;
/// - they are methods named `get`, `delete`, `remove`, `count`, `clear`,
///   `exists`, `read`, `stream`, `update`, `upsert`, `insert` or `save`
///   followed by a word, as `deleteRun`, unless they take two named
///   parameters or more: `saveScroll(visitId:, scrollable:)` is a command
///   of the domain and stays;
/// - they give a `Stream`, are not named `stream`, and their name starts
///   with `watch`, `observe`, `listen` or `on`, or ends with `Stream` or
///   `Changes` over values: `Stream<void> changes`, a plural noun of
///   events, stays.
///
/// On every class that declares `initialize`, a root or not, a method named
/// `close` is reported too: what `initialize` sets up, `dispose` tears down.
///
/// A member that overrides another one, the files of a Pigeon input and the
/// generated files are left alone.
///
/// The rule is off until a package turns it on, under the `diagnostics:` of
/// the plugin in its `analysis_options.yaml`.
final class RootSelectors extends CodeRule {
  /// The diagnostic: `{0}` is the member, `{1}` the class, `{2}` what is
  /// wrong and `{3}` what to do.
  static const LintCode code = LintCode(
    'root_selectors',
    "'{0}' on '{1}' {2}.",
    correctionMessage: '{3}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The ends of the names of the roots of data.
  static const List<String> rootSuffixes = <String>[
    'Dao',
    'Store',
    'Storage',
    'Repository',
    'Cache',
    'CacheClient',
    'Entries',
    'Book',
  ];

  /// The class a selection extends.
  static const String selection = 'Selection';

  /// The teardown that `initialize` pairs with.
  static const String dispose = 'dispose';

  /// The teardown that [dispose] replaces.
  static const String _close = 'close';

  /// A read of one entry by its key.
  static final RegExp _lookup = RegExp(r'^(find|lookup)([A-Z0-9].*)?$');

  /// An operation whose name goes on with a word.
  static final RegExp _operation = RegExp(
    r'^(get|delete|remove|count|clear|exists|read|stream|update|upsert|insert|save)([A-Z0-9].*)$',
  );

  /// The start of the name of a stream of a state.
  static final RegExp _streamStart = RegExp(r'^(watch|observe|listen|on)([A-Z0-9]|$)');

  /// The rule, as the plugins register it.
  RootSelectors()
    : super(code: code, description: 'A root of data reads and writes through a selector and an operation.');

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addClassDeclaration(this, visitor)
      ..addMixinDeclaration(this, visitor)
      ..addExtensionTypeDeclaration(this, visitor);
  }
}

/// Reports the members that break [RootSelectors].
final class _Visitor extends RuleVisitor<RootSelectors> {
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
    final owner = element.name ?? '';
    final isRoot = element is ClassElement && _isRoot(element);
    final isSetUp = declaresInitialize(element);
    for (final member in members) {
      if (member is! MethodDeclaration || overridesInherited(member.declaredFragment?.element)) continue;
      final finding = isSetUp && _isClose(member) ? _Finding.close : (isRoot ? _finding(member) : null);
      if (finding == null) continue;
      rule.reportAtToken(member.name, arguments: <Object>[member.name.lexeme, owner, finding.what, finding.fix]);
    }
  }

  static bool _isRoot(ClassElement element) {
    final name = element.name ?? '';
    return RootSelectors.rootSuffixes.any(name.endsWith) ||
        element.allSupertypes.any((type) => type.element.name == RootSelectors.selection);
  }

  static bool _isClose(MethodDeclaration member) =>
      !member.isGetter && !member.isSetter && member.name.lexeme == RootSelectors._close;

  static _Finding? _finding(MethodDeclaration member) {
    if (member.isStatic || member.isSetter || member.isOperator) return null;
    final name = bareName(member.name.lexeme);
    if (RootSelectors._lookup.hasMatch(name)) return _Finding.lookup;
    final operation = RootSelectors._operation.firstMatch(name);
    if (operation != null && !member.isGetter && _namedCount(member) < 2) {
      return _Finding.operation(operationOf(operation[1] ?? ''));
    }
    if (name != 'stream' && _isStreamOfState(member: member, name: name)) return _Finding.stream;
    return null;
  }

  static int _namedCount(MethodDeclaration member) =>
      member.parameters?.parameters.where((parameter) => parameter.isNamed).length ?? 0;

  /// Whether [member] gives a `Stream` and [name] says it is one of a state,
  /// rather than a plural noun of events.
  static bool _isStreamOfState({required MethodDeclaration member, required String name}) {
    final returned = member.declaredFragment?.element.returnType;
    if (returned == null) return false;
    final stream = awaitedType(returned);
    if (stream is! InterfaceType || !stream.isDartAsyncStream) return false;
    if (RootSelectors._streamStart.hasMatch(name)) return true;
    final isOfValues = stream.typeArguments.isEmpty || stream.typeArguments.first is! VoidType;
    return isOfValues && (name.endsWith('Stream') || name.endsWith('Changes'));
  }
}

/// What is wrong with a member of a root, and what to do: the `{2}` and
/// `{3}` of [RootSelectors.code].
final class _Finding {
  /// A read of one entry by its key.
  static const _Finding lookup = _Finding(
    what: 'reads one entry by its key',
    fix: "Write 'key(id).get()', or a selector named after the column, as 'url(url).get()'.",
  );

  /// A stream of a state.
  static const _Finding stream = _Finding(
    what: 'gives a stream of entries without a selector',
    fix: "Write a selector whose 'stream()' gives it, as 'all.stream()' or 'key(id).stream()'.",
  );

  /// A teardown named `close`.
  static const _Finding close = _Finding(
    what: "tears down what 'initialize' set up",
    fix: "Name it '${RootSelectors.dispose}'.",
  );

  /// What is wrong.
  final String what;

  /// What to do.
  final String fix;

  const _Finding({required this.what, required this.fix});

  /// A read or a write whose name holds the selection, made [operation].
  factory _Finding.operation(String operation) => _Finding(
    what: 'puts the selection in the name of the operation',
    fix: "Write a selector, then '$operation()', as 'key(id).$operation()' or 'all.$operation()'.",
  );
}
