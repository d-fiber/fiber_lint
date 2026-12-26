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
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_lint/src/analysis/members/setup.dart';
import 'package:fiber_lint/src/analysis/names/boolean_declaration.dart';
import 'package:fiber_lint/src/analysis/names/declared_name.dart';
import 'package:fiber_lint/src/analysis/names/name_words.dart';
import 'package:fiber_lint/src/base/rule/code_rule.dart';
import 'package:fiber_lint/src/base/rule/rule_visitor.dart';

/// A warning on a name that holds the word `watch`: what gives a `Stream`
/// is named `stream`, what registers a callback is named `follow`.
///
/// One word per meaning: a reader who sees `stream` knows a `Stream` comes
/// back, and one who sees `follow` knows a callback is kept, where `watch`
/// says neither.
///
/// Bad, then good:
///
/// ```dart
/// Stream<List<Task>> watchAll();
/// void watch({required VoidCallback onChange});
/// final Stopwatch _watch = Stopwatch();
///
/// ListSelection<Task> get all; // all.stream()
/// void follow({required VoidCallback onChange});
/// final Stopwatch _stopwatch = Stopwatch();
/// ```
///
/// Every declared name is read, private or public: a class, a mixin, an
/// enum and its values, an extension, an extension type, a typedef, a
/// method, a function, a named constructor, a field, a variable and a
/// parameter. Its words are cut at each `_` and where the case changes, and
/// one of them is `watch`, `watches`, `watched`, `watcher`, `watchers`,
/// `watching` or `watchable`. The correction follows the type: a `Stream`
/// is named `stream`, a `Stopwatch` `stopwatch`, a `Timer` or a `Duration`
/// after the poll, anything else with `follow`.
///
/// Not reported:
///
/// - `Stopwatch`, `swatch` and `ColorSwatch`: the words are whole, and
///   `stopwatch` and `swatch` are one word each; `CloudWatch`, a proper
///   noun, as in `cloudWatchRegion`;
/// - the uses of names declared elsewhere, as `ProcessSignal.sigint.watch()`
///   or `DirectoryWatcher(path)`: only declarations are read;
/// - a member that overrides another one, and its parameters, as the
///   overridden member is reported where it is declared, or its name is
///   imposed by another package; an `external` declaration;
/// - the files of a Pigeon input, and the fields of a `@Json` model, a
///   `@Table`, a `@DatabaseView` or a `@Job`, whose names are read by the
///   native code or written as data keys;
/// - string literals and comments.
///
/// Unlike the other rules, this one reads the generated files too, as
/// `.g.dart` parts: a generator that writes the word is seen in the package
/// that runs it. A package that excludes them under `analyzer: exclude:`
/// still keeps them from every rule.
///
/// The rule is off until a package turns it on, under the `diagnostics:` of
/// the plugin in its `analysis_options.yaml`.
final class NoWatchWord extends CodeRule {
  /// The diagnostic: `{0}` is the name, `{1}` what to do.
  static const LintCode code = LintCode(
    'no_watch_word',
    "'{0}' holds the word 'watch': a stream is named 'stream', a callback subscription 'follow'.",
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The words that say `watch`.
  static const List<String> words = <String>[
    'watch',
    'watches',
    'watched',
    'watcher',
    'watchers',
    'watching',
    'watchable',
  ];

  /// The word before `watch` in `CloudWatch`, a proper noun.
  static const String _cloud = 'cloud';

  /// The rule, as the plugins register it.
  NoWatchWord() : super(code: code, description: "No declared name holds the word 'watch'.");

  /// Whether one word of [name] is one of [words], the `Watch` of
  /// `CloudWatch` left out.
  static bool isReported(String name) {
    final split = nameWords(name);
    for (var index = 0; index < split.length; index++) {
      final isCloudWatch = index > 0 && split[index - 1] == _cloud;
      if (words.contains(split[index]) && !isCloudWatch) return true;
    }
    return false;
  }

  /// What to do with a name whose declaration gives [type], the `{1}` of
  /// [code].
  static String correction(DartType? type) {
    final value = type == null ? null : awaitedType(type);
    if (value != null && value.isDartAsyncStream) return "Name it 'stream', or after the events it gives.";
    final name = value?.element?.name;
    if (name == 'Stopwatch') return "Name it 'stopwatch'.";
    if (name == 'Timer' || name == 'Duration') return "Name it after the poll, as 'pollPeriod'.";
    return "Name it with 'follow', as 'follow', 'follower' or 'isFollowed'.";
  }

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addClassDeclaration(this, visitor)
      ..addMixinDeclaration(this, visitor)
      ..addEnumDeclaration(this, visitor)
      ..addEnumConstantDeclaration(this, visitor)
      ..addExtensionDeclaration(this, visitor)
      ..addExtensionTypeDeclaration(this, visitor)
      ..addGenericTypeAlias(this, visitor)
      ..addFunctionTypeAlias(this, visitor)
      ..addConstructorDeclaration(this, visitor)
      ..addMethodDeclaration(this, visitor)
      ..addFunctionDeclaration(this, visitor)
      ..addVariableDeclaration(this, visitor)
      ..addDeclaredIdentifier(this, visitor)
      ..addDeclaredVariablePattern(this, visitor)
      ..addRegularFormalParameter(this, visitor);
  }
}

/// Reports the declarations that break [NoWatchWord], in the generated
/// files too.
final class _Visitor extends RuleVisitor<NoWatchWord> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitClassDeclaration(ClassDeclaration node) => _check(node);

  @override
  void visitMixinDeclaration(MixinDeclaration node) => _check(node);

  @override
  void visitEnumDeclaration(EnumDeclaration node) => _check(node);

  @override
  void visitEnumConstantDeclaration(EnumConstantDeclaration node) => _check(node);

  @override
  void visitExtensionDeclaration(ExtensionDeclaration node) => _check(node);

  @override
  void visitExtensionTypeDeclaration(ExtensionTypeDeclaration node) => _check(node);

  @override
  void visitGenericTypeAlias(GenericTypeAlias node) => _check(node);

  @override
  void visitFunctionTypeAlias(FunctionTypeAlias node) => _check(node);

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) => _check(node);

  @override
  void visitMethodDeclaration(MethodDeclaration node) => _check(node);

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) => _check(node);

  @override
  void visitVariableDeclaration(VariableDeclaration node) => _check(node);

  @override
  void visitDeclaredIdentifier(DeclaredIdentifier node) => _check(node);

  @override
  void visitDeclaredVariablePattern(DeclaredVariablePattern node) => _check(node);

  @override
  void visitRegularFormalParameter(RegularFormalParameter node) => _check(node);

  void _check(AstNode node) {
    final unit = context.currentUnit;
    if (unit == null || isPigeonInput(unit.unit)) return;
    final declared = declaredNameOf(node);
    if (declared == null || declared.isImposed) return;
    final name = declared.name.lexeme;
    if (!NoWatchWord.isReported(name)) return;
    rule.reportAtToken(declared.name, arguments: <Object>[name, NoWatchWord.correction(declared.type)]);
  }
}
