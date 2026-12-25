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
import 'package:analyzer/dart/element/element.dart';

/// The functions that some files name as a value, given to another
/// function, kept in a variable or returned, rather than only called.
///
/// Dart then calls them itself, with the parameters their type gives, so a
/// rule or a fix about how parameters are written leaves them alone. The
/// files are read once, so a rule asks for every declaration of a library
/// without reading the library again each time:
///
/// ```dart
/// final tornOff = TornOffFunctions.of(<CompilationUnit>[for (final unit in context.allUnits) unit.unit]);
/// if (tornOff.contains(element)) return;
/// ```
final class TornOffFunctions {
  final List<Element> _functions;

  const TornOffFunctions._(this._functions);

  /// The functions that [units] name as a value, as `tasks.sort(compare)`
  /// or `final add = sum;`.
  factory TornOffFunctions.of(List<CompilationUnit> units) {
    final finder = _TearOffs();
    for (final unit in units) {
      unit.accept(finder);
    }
    return TornOffFunctions._(finder.functions);
  }

  /// Whether [function] is named as a value in the files read.
  bool contains(ExecutableElement function) => _functions.contains(function.baseElement);
}

/// Collects the functions named as a value.
final class _TearOffs extends RecursiveAstVisitor<void> {
  final List<Element> functions = <Element>[];

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element?.baseElement;
    if (element is ExecutableElement &&
        element is! PropertyAccessorElement &&
        !node.inDeclarationContext() &&
        !_isCalled(node) &&
        !functions.contains(element)) {
      functions.add(element);
    }
  }

  /// Whether [node] is the function of a call, as `compare(a, b)` or
  /// `sorter.compare(a, b)`.
  static bool _isCalled(SimpleIdentifier node) {
    final parent = node.parent;
    return switch (parent) {
      MethodInvocation(:final methodName) => identical(methodName, node),
      PrefixedIdentifier(:final identifier) when identical(identifier, node) => _isCalledWhole(parent),
      PropertyAccess(:final propertyName) when identical(propertyName, node) => _isCalledWhole(parent),
      FunctionExpressionInvocation(:final function) => identical(function, node),
      _ => false,
    };
  }

  static bool _isCalledWhole(Expression expression) {
    final parent = expression.parent;
    return parent is FunctionExpressionInvocation && identical(parent.function, expression);
  }
}
