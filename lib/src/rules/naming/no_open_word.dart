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
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_lint/src/analysis/library/own_element.dart';
import 'package:fiber_lint/src/analysis/members/inherited_member.dart';
import 'package:fiber_lint/src/analysis/members/serialized_field.dart';
import 'package:fiber_lint/src/analysis/members/setup.dart';
import 'package:fiber_lint/src/analysis/names/boolean_declaration.dart';
import 'package:fiber_lint/src/analysis/names/name_words.dart';
import 'package:fiber_lint/src/base/rule/code_rule.dart';
import 'package:fiber_lint/src/base/rule/rule_visitor.dart';

/// A warning on an `open` that sets an object up: the object is built
/// with its constructor, then set up by `initialize`, and says it is with
/// `Observable<bool> isInitialized`.
///
/// Only the setup is named `initialize`. Every other `open` keeps its name:
/// a page, a settings screen or a route shown to the user, a file read, a
/// session started.
///
/// Bad, then good:
///
/// ```dart
/// final class TasksDao {
///   static Future<TasksDao> open({required String path}) async { ... }
///   void close() { ... }
/// }
/// final dao = await TasksDao.open(path: path);
///
/// final class TasksDao with Initializable {
///   Future<void> initialize({required String path}) => initializing(() async { ... });
///   Future<void> dispose() => disposing(() async { ... });
/// }
/// final dao = TasksDao();
/// await dao.initialize(path: path);
/// ```
///
/// A name holds `open` when one of its words, cut at each `_` and where the
/// case changes, is `open`, `opens`, `opened`, `opening` or `opener`. Four
/// shapes are reported, and only them:
///
/// 1. a static method of a class `C` with such a name, that returns `C` or
///    `Future<C>`, as `static Future<TasksDao> open()`;
/// 2. a top-level function with such a name that returns `T` or
///    `Future<T>`, where `T` is a class of the package with a `close` or a
///    `dispose` method, as `Future<MediaEntries> openMediaCache()`;
/// 3. a method with such a name, not static, on a class that also declares
///    `initialize`, as `Future<void> openConnection()` next to it;
/// 4. a getter or a field named `isOpen` or `isOpened`, of type `bool` or
///    `Observable<bool>`, on a class that declares `initialize`: the class
///    exposes `Observable<bool> isInitialized` instead.
///
/// Not reported:
///
/// - any other `open`, as `RouteNavigation.open(location)`,
///   `Permissions.openSettings()`, `Sessions.open()` or a `bool isOpen` of a
///   panel on a class without `initialize`;
/// - `openRead` and `openWrite`, which mirror `File` of `dart:io`, and
///   `OpenId`, `OpenID` or `openId`, a proper noun;
/// - a member that overrides another one, as the overridden member is
///   reported where it is declared, or its name is imposed by another
///   package;
/// - the files of a Pigeon input, the fields of a `@Json` model, a `@Table`,
///   a `@DatabaseView` or a `@Job`, and the generated files.
///
/// The rule is off until a package turns it on, under the `diagnostics:` of
/// the plugin in its `analysis_options.yaml`.
final class NoOpenWord extends CodeRule {
  /// The diagnostic: `{0}` is the name, `{1}` the class it sets up and `{2}`
  /// what to do.
  static const LintCode code = LintCode(
    'no_open_word',
    "'{0}' names the setup of '{1}' with 'open'.",
    correctionMessage: '{2}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The words that say `open`.
  static const List<String> words = <String>['open', 'opens', 'opened', 'opening', 'opener'];

  /// The names that mirror `File` of `dart:io`.
  static const List<String> fileMirrors = <String>['openRead', 'openWrite'];

  /// The names of the flags of the setup that `isInitialized` replaces.
  static const List<String> flags = <String>['isOpen', 'isOpened'];

  /// The teardowns that tell a class is set up.
  static const List<String> teardowns = <String>['close', 'dispose'];

  /// What to do with a static method or a function that builds and sets up.
  static const String constructThenInitialize = "Construct it, then call 'initialize()' on it.";

  /// What to do with a method that sets up next to `initialize`.
  static const String setUpInInitialize = "Do the setup in 'initialize()'.";

  /// What to do with a flag of the setup.
  static const String exposeInitialized = "Expose 'Observable<bool> isInitialized' instead.";

  /// The rule, as the plugins register it.
  NoOpenWord() : super(code: code, description: "The setup of a class is named 'initialize', not 'open'.");

  /// Whether [name] says `open`, and is neither a mirror of `dart:io` nor
  /// `OpenId`.
  static bool saysOpen(String name) {
    if (fileMirrors.contains(bareName(name))) return false;
    final split = nameWords(name);
    for (var index = 0; index < split.length; index++) {
      final isOpenId = split[index] == 'open' && index + 1 < split.length && split[index + 1] == 'id';
      if (words.contains(split[index]) && !isOpenId) return true;
    }
    return false;
  }

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addMethodDeclaration(this, visitor)
      ..addFunctionDeclaration(this, visitor)
      ..addFieldDeclaration(this, visitor);
  }
}

/// Reports the declarations that break [NoOpenWord].
final class _Visitor extends RuleVisitor<NoOpenWord> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final element = node.declaredFragment?.element;
    final owner = element?.enclosingElement;
    if (!_isChecked || element == null || owner is! InterfaceElement || overridesInherited(element)) return;
    final name = node.name.lexeme;
    final ownerName = owner.name ?? '';
    if (node.isGetter) {
      if (NoOpenWord.flags.contains(name) && declaresInitialize(owner) && _isFlag(element.returnType)) {
        _report(name: node.name, owner: ownerName, fix: NoOpenWord.exposeInitialized);
      }
      return;
    }
    if (node.isSetter || node.isOperator || !NoOpenWord.saysOpen(name)) return;
    if (element.isStatic && _builds(type: element.returnType, element: owner)) {
      _report(name: node.name, owner: ownerName, fix: NoOpenWord.constructThenInitialize);
    } else if (!element.isStatic && name != initializeName && declaresInitialize(owner)) {
      _report(name: node.name, owner: ownerName, fix: NoOpenWord.setUpInInitialize);
    }
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (!_isChecked || node.parent is! CompilationUnit || node.isGetter || node.isSetter) return;
    if (!NoOpenWord.saysOpen(node.name.lexeme)) return;
    final returned = node.declaredFragment?.element.returnType;
    final built = returned == null ? null : awaitedType(returned);
    if (built is! InterfaceType || !_isOwnSetUpClass(built.element)) return;
    _report(name: node.name, owner: built.element.name ?? '', fix: NoOpenWord.constructThenInitialize);
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    final owner = node.parent?.parent;
    final element = switch (owner) {
      ClassDeclaration() => owner.declaredFragment?.element,
      MixinDeclaration() => owner.declaredFragment?.element,
      ExtensionTypeDeclaration() => owner.declaredFragment?.element,
      _ => null,
    };
    if (!_isChecked || element == null || !declaresInitialize(element)) return;
    for (final variable in node.fields.variables) {
      final field = variable.declaredFragment?.element;
      if (!NoOpenWord.flags.contains(variable.name.lexeme) ||
          field == null ||
          overridesInherited(field) ||
          isSerializedField(field) ||
          !_isFlag(field.type)) {
        continue;
      }
      _report(name: variable.name, owner: element.name ?? '', fix: NoOpenWord.exposeInitialized);
    }
  }

  /// Whether the file is one the rule reads: neither generated nor a Pigeon
  /// input.
  bool get _isChecked {
    final unit = context.currentUnit;
    return unit != null && !isGenerated && !isPigeonInput(unit.unit);
  }

  void _report({required Token name, required String owner, required String fix}) =>
      rule.reportAtToken(name, arguments: <Object>[name.lexeme, owner, fix]);

  /// Whether [type] is [element], or a `Future` of it.
  static bool _builds({required DartType type, required InterfaceElement element}) {
    final built = awaitedType(type);
    return built is InterfaceType && built.element == element;
  }

  /// Whether [element] is a class of the package with a `close` or a
  /// `dispose` method, its own or one it inherits.
  bool _isOwnSetUpClass(InterfaceElement element) {
    if (!isOwnElement(element: element, context: context)) return false;
    final owners = <InterfaceElement>[element, ...element.allSupertypes.map((type) => type.element)];
    return owners.any((owner) => NoOpenWord.teardowns.any((name) => owner.getMethod(name) != null));
  }

  /// Whether [type] is `bool` or `Observable<bool>`.
  static bool _isFlag(DartType type) => type.isDartCoreBool || isObservableBoolean(type);
}
