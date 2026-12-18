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
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';

/// Whether a function is named as a value somewhere in its library, given
/// to another function, kept in a variable or returned, rather than only
/// called.
///
/// Dart then calls it itself, with the parameters its type gives, so a rule
/// about how parameters are written leaves it alone:
///
/// ```dart
/// if (TearOff.isTakenIn(function: element, context: context)) return;
/// ```
// ignore: avoid_classes_with_only_static_members
abstract final class TearOff {
  /// Whether some file of the library of [context] names [function] as a
  /// value, as `tasks.sort(compare)` or `final add = sum;`.
  static bool isTakenIn({required ExecutableElement function, required RuleContext context}) {
    final finder = _TearOffs(function);
    for (final unit in context.allUnits) {
      unit.unit.accept(finder);
      if (finder.isFound) return true;
    }
    return false;
  }
}

/// Finds whether [function] is named as a value, not called.
final class _TearOffs extends RecursiveAstVisitor<void> {
  final ExecutableElement function;
  bool isFound = false;

  _TearOffs(this.function);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!isFound &&
        !node.inDeclarationContext() &&
        node.element?.baseElement == function.baseElement &&
        !_isCalled(node)) {
      isFound = true;
    }
  }

  /// Whether [node] is the name of a call, as `compare(a, b)` or
  /// `Sorter.compare(a, b)`, rather than the value of the function.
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
