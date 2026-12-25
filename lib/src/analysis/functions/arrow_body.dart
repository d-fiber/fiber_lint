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

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/type_system.dart';

/// A block body that does only one thing, and the `=>` body that replaces
/// it.
///
/// ```dart
/// Future<void> save() async {
///   await store();
/// }
/// ```
///
/// becomes `Future<void> save() => store();`.
final class ArrowBody {
  /// The block body to replace.
  final BlockFunctionBody body;

  /// The one expression the new body returns.
  final Expression expression;

  /// Whether `async` and `await` go away, the body returning the future
  /// itself.
  final bool isAsyncDropped;

  /// Whether the new body ends with `;`: a method or a named function does,
  /// a callback does not.
  final bool isSemicolonNeeded;

  /// The [body] written as `=> expression`.
  const ArrowBody({
    required this.body,
    required this.expression,
    required this.isAsyncDropped,
    required this.isSemicolonNeeded,
  });

  /// Where the replaced text starts: at `async` when it goes away, at the
  /// block otherwise.
  int get offset => isAsyncDropped ? body.offset : body.block.offset;

  /// Where the replaced text ends.
  int get end => body.end;

  /// The new body, read from [content], the text of the file.
  String replacement(String content) {
    final source = content.substring(expression.offset, expression.end);
    return '=> $source${isSemicolonNeeded ? ';' : ''}';
  }

  /// The `=>` body of [body], or `null` when [body] is not a block that does
  /// only one thing, or cannot become `=>` without changing its type.
  ///
  /// A block with a comment is left alone, so no comment is ever lost.
  static ArrowBody? of({required FunctionBody body, required TypeSystem typeSystem}) {
    if (body is! BlockFunctionBody || body.isGenerator) return null;
    final statements = body.block.statements;
    if (statements.length != 1 || _hasComment(body.block)) return null;
    final statement = statements.single;
    final Expression? expression;
    final bool isReturningValue;
    if (statement is ReturnStatement) {
      expression = statement.expression;
      isReturningValue = true;
    } else if (statement is ExpressionStatement) {
      expression = statement.expression;
      isReturningValue = false;
    } else {
      return null;
    }
    if (expression == null || returnsWidget(expression)) return null;
    final declared = _declaredReturnType(body);
    final isSemicolonNeeded = _needsSemicolon(body);
    if (body.isAsynchronous && expression is AwaitExpression) {
      final future = expression.expression;
      final type = future.staticType;
      if (type != null &&
          type.isDartAsyncFuture &&
          type.nullabilitySuffix == NullabilitySuffix.none &&
          body.block.leftBracket.precedingComments == null &&
          (declared == null || typeSystem.isAssignableTo(type, declared))) {
        return ArrowBody(body: body, expression: future, isAsyncDropped: true, isSemicolonNeeded: isSemicolonNeeded);
      }
    }
    if (!isReturningValue && !_dropsResult(body: body, declared: declared, result: expression.staticType)) {
      return null;
    }
    return ArrowBody(body: body, expression: expression, isAsyncDropped: false, isSemicolonNeeded: isSemicolonNeeded);
  }

  /// Whether [expression] is a Flutter widget, which the app side writes in
  /// a block with `return`, as `widget_builder_block_body` asks.
  static bool returnsWidget(Expression expression) {
    final type = expression.staticType;
    if (type is! InterfaceType) return false;
    return <InterfaceType>[type, ...type.element.allSupertypes].any(
      (candidate) =>
          candidate.element.name == 'Widget' &&
          (candidate.element.library.uri.toString().startsWith('package:flutter/')),
    );
  }

  /// Whether [block] holds a comment, which a `=>` body would lose.
  static bool _hasComment(Block block) {
    var token = block.leftBracket.next;
    while (token != null) {
      if (token.precedingComments != null) return true;
      if (identical(token, block.rightBracket)) return false;
      token = token.next;
    }
    return false;
  }

  /// The return type written before the function, or for a callback the
  /// return type of the parameter it is given to, as in
  /// `onPressed(void Function() callback)`. `null` when the type is inferred
  /// and follows the new body.
  static DartType? _declaredReturnType(FunctionBody body) {
    final parent = body.parent;
    if (parent is MethodDeclaration) {
      return parent.returnType == null ? null : parent.declaredFragment?.element.returnType;
    }
    if (parent is FunctionExpression) {
      final declaration = parent.parent;
      if (declaration is FunctionDeclaration && declaration.returnType != null) {
        return declaration.declaredFragment?.element.returnType;
      }
      if (declaration is! FunctionDeclaration) {
        final type = parent.correspondingParameter?.baseElement.type;
        return type is FunctionType && !_isGeneric(type.returnType) ? type.returnType : null;
      }
    }
    return null;
  }

  /// Whether [type] holds a type parameter, such as the `T` of
  /// `Future.delayed(duration, () => ...)`, which the new body infers.
  static bool _isGeneric(DartType type) => switch (type) {
    TypeParameterType() => true,
    InterfaceType(:final typeArguments) => typeArguments.any(_isGeneric),
    FunctionType(:final returnType, :final formalParameters) =>
      _isGeneric(returnType) || formalParameters.any((parameter) => _isGeneric(parameter.type)),
    _ => false,
  };

  /// Whether the function of [body] gives nothing to its caller once its
  /// one expression, of type [result], becomes its `=>` body: the block
  /// returned no value, so the arrow keeps its meaning only when the value
  /// is void, or when the function is declared to return [declared] `void`,
  /// `Future<void>` or `FutureOr<void>`. A function returning `dynamic`, a
  /// nullable type or a type parameter would return the value where the
  /// block returned `null`.
  static bool _dropsResult({required FunctionBody body, required DartType? declared, required DartType? result}) {
    if (result == null || result is VoidType || result is NeverType || result.isDartCoreNull) return true;
    if (declared is VoidType) return true;
    if (!body.isAsynchronous || declared is! InterfaceType) return false;
    return (declared.isDartAsyncFuture || declared.isDartAsyncFutureOr) && declared.typeArguments.single is VoidType;
  }

  /// Whether the `=>` body of [body] ends with `;`.
  static bool _needsSemicolon(FunctionBody body) {
    final parent = body.parent;
    return parent is MethodDeclaration || (parent is FunctionExpression && parent.parent is FunctionDeclaration);
  }
}
