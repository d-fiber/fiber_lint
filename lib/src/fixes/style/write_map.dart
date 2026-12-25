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

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/precedence.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/src/analysis/control/collection_for.dart';

/// The quick fix of `prefer_map_over_collection_for`: writes the literal
/// with `map`, as `tasks.map((task) => task.title).toList()` for
/// `[for (final task in tasks) task.title]`.
///
/// A body that only calls a function on the element gives the function
/// itself, as `downloads.map(_paused)`, as `unnecessary_lambdas` asks. The
/// type of the loop variable is kept when it is written, and the type
/// argument of the literal goes to `map` only when the values would give
/// another type: `<Object>[for (final task in tasks) task.title]` becomes
/// `tasks.map<Object>((task) => task.title).toList()`.
final class WriteMap extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.writeMap', DartFixKindPriority.standard, 'Write it with map');

  /// The fix for the diagnostic of [context].
  WriteMap({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final literal = node.thisOrAncestorOfType<TypedLiteral>();
    final mapping = literal == null ? null : CollectionFor.of(literal);
    if (literal == null || mapping == null) return;
    final content = unitResult.content;
    String source(AstNode node) => content.substring(node.offset, node.end);
    final iterable = mapping.iterable;
    final target = iterable.precedence < Precedence.postfix ? '(${source(iterable)})' : source(iterable);
    final variable = mapping.variable;
    final parameter = variable.name.lexeme;
    final end = mapping.isSet ? 'toSet' : 'toList';
    final function = _tearOff(mapping) ?? '($parameter) => ${source(mapping.body)}';
    final type = _typeArgument(literal: literal, body: mapping.body);
    final written = type == null ? null : _writtenTypeArgument(literal);
    await builder.addDartFileEdit(file, (builder) {
      builder.addReplacement(SourceRange(literal.offset, literal.length), (builder) {
        builder.write('$target.map');
        if (written != null) {
          builder.write('<$written>');
        } else if (type != null) {
          builder
            ..write('<')
            ..writeType(type)
            ..write('>');
        }
        builder.write('($function).$end()');
      });
    });
  }

  /// The function that [mapping] calls on each element, as `_isRunning` for
  /// `_isRunning(download)` or `Download.new` for `Download(id)`, which
  /// `map` takes as it is; `null` when the body does more, or when naming
  /// the function could change what it calls.
  ///
  /// It follows `unnecessary_lambdas`, so the fix leaves nothing that the
  /// lint would report: a function, a method, generic or not, and a
  /// constructor not written `const` are named, but not a method of a
  /// target that is not final, a `?.`, a cascade or a callable object.
  String? _tearOff(CollectionFor mapping) {
    final body = mapping.body;
    final content = unitResult.content;
    final variable = mapping.variable.declaredFragment?.element;
    if (variable == null) return null;
    bool passesTheElement(ArgumentList list) {
      final arguments = list.arguments;
      return arguments.length == 1 &&
          arguments.single is SimpleIdentifier &&
          (arguments.single as SimpleIdentifier).element == variable;
    }

    switch (body) {
      case InstanceCreationExpression(:final constructorName, :final argumentList, :final keyword):
        if (keyword?.lexeme == 'const' || !passesTheElement(argumentList)) return null;
        final written = content.substring(constructorName.offset, constructorName.end);
        return constructorName.name == null ? '$written.new' : written;
      case MethodInvocation(:final argumentList, :final target, :final methodName, :final typeArguments):
        if (body.isNullAware || body.isCascaded || !passesTheElement(argumentList)) return null;
        final isFunction = switch (methodName.element) {
          TopLevelFunctionElement() || LocalFunctionElement() || MethodElement() => true,
          _ => false,
        };
        if (!isFunction || (target != null && !_isStable(target))) return null;
        return content.substring(body.offset, typeArguments?.end ?? methodName.end);
      default:
        return null;
    }
  }

  /// Whether [target] names the same object each time it is read: a class,
  /// an import prefix, `this`, or a final or constant variable.
  static bool _isStable(Expression target) {
    if (target is ThisExpression) return true;
    final element = switch (target) {
      SimpleIdentifier(:final element) => element,
      PrefixedIdentifier(:final element) => element,
      _ => null,
    };
    return switch (element) {
      InterfaceElement() || ExtensionElement() || TypeAliasElement() || PrefixElement() => true,
      VariableElement(:final isFinal, :final isConst) => isFinal || isConst,
      GetterElement(:final variable) => !variable.isOriginGetterSetter && (variable.isFinal || variable.isConst),
      _ => false,
    };
  }

  /// The type argument written on [literal], as `Task` for `<Task>[...]`,
  /// or `null`.
  String? _writtenTypeArgument(TypedLiteral literal) {
    final written = literal.typeArguments?.arguments;
    if (written == null || written.length != 1) return null;
    return unitResult.content.substring(written.single.offset, written.single.end);
  }

  /// The type argument of `map`, the element type of [literal], when the
  /// values of [body] would give another one, or `null`. It is written with
  /// the prefix of its import, and imported when the file does not import
  /// it yet.
  static DartType? _typeArgument({required TypedLiteral literal, required Expression body}) {
    final type = literal.staticType;
    final valueType = body.staticType;
    if (type is! InterfaceType || type.typeArguments.length != 1 || valueType == null) return null;
    final elementType = type.typeArguments.single;
    return elementType == valueType ? null : elementType;
  }
}
