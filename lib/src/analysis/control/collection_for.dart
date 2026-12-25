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
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';

/// A list or a set literal that only maps each element of an iterable to a
/// value, as `[for (final task in tasks) task.title]`: it reads as
/// `tasks.map((task) => task.title).toList()`.
///
/// The literal holds one element, a `for` over an iterable with a declared
/// variable (`for (final task in tasks)`), whose body is an expression: no
/// `if`, no spread, no nested `for`, no `await`.
///
/// ```dart
/// final mapping = CollectionFor.of(literal);
/// if (mapping != null) print(mapping.variable.name.lexeme);
/// ```
final class CollectionFor {
  /// The literal, a `ListLiteral` or a set `SetOrMapLiteral`.
  final TypedLiteral literal;

  /// The `for` element, the only element of [literal].
  final ForElement element;

  /// The variable of the loop, as `final task`.
  final DeclaredIdentifier variable;

  /// The iterable read by the loop.
  final Expression iterable;

  /// The value written for each element.
  final Expression body;

  const CollectionFor._({
    required this.literal,
    required this.element,
    required this.variable,
    required this.iterable,
    required this.body,
  });

  /// Whether [literal] is a set, which `map` then turns back into a set
  /// with `toSet()`.
  bool get isSet => literal is SetOrMapLiteral;

  /// The mapping that [literal] writes, or `null` when it does more than
  /// map, or is no list nor set.
  static CollectionFor? of(TypedLiteral literal) {
    final NodeList<CollectionElement> elements;
    switch (literal) {
      case ListLiteral():
        elements = literal.elements;
      case SetOrMapLiteral(isSet: true):
        elements = literal.elements;
      default:
        return null;
    }
    if (elements.length != 1) return null;
    final element = elements.single;
    if (element is! ForElement || element.awaitKeyword != null) return null;
    final parts = element.forLoopParts;
    final body = element.body;
    if (parts is! ForEachPartsWithDeclaration || body is! Expression || _awaits(body) || _casts(parts)) return null;
    return CollectionFor._(
      literal: literal,
      element: element,
      variable: parts.loopVariable,
      iterable: parts.iterable,
      body: body,
    );
  }

  /// Whether the loop variable of [parts] declares a type the elements of
  /// the iterable do not have, as `for (final String name in values)` over
  /// a `List<dynamic>`: the loop casts each element, which `map` would not.
  static bool _casts(ForEachPartsWithDeclaration parts) {
    final variable = parts.loopVariable;
    if (variable.type == null) return false;
    final declared = variable.declaredFragment?.element.type;
    final element = _elementType(parts.iterable.staticType);
    return declared == null || element == null || declared != element;
  }

  /// The type of the elements of [type], an `Iterable`, or `null`.
  static DartType? _elementType(DartType? type) {
    if (type is! InterfaceType) return null;
    for (final candidate in <InterfaceType>[type, ...type.allSupertypes]) {
      if (candidate.isDartCoreIterable) return candidate.typeArguments.single;
    }
    return null;
  }

  static bool _awaits(Expression body) {
    final finder = _AwaitFinder();
    body.accept(finder);
    return finder.isFound;
  }
}

/// Finds an `await` in an expression, out of the functions it declares.
final class _AwaitFinder extends RecursiveAstVisitor<void> {
  bool isFound = false;

  @override
  void visitAwaitExpression(AwaitExpression node) => isFound = true;

  @override
  void visitFunctionExpression(FunctionExpression node) {}
}
