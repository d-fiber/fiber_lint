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

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_lint/src/fixes/parameters/parameter_edits.dart';

/// The functions whose parameters a quick fix rewrites together: the
/// function of the diagnostic, the methods that override it, and what each
/// kind of fix follows with them, so that the package still compiles.
abstract class RelatedFunctions {
  /// The function of the diagnostic first, then its overrides.
  final List<ExecutableElement> functions;

  /// The functions related to [function], so far only itself.
  RelatedFunctions(ExecutableElement function) : functions = <ExecutableElement>[function.baseElement];

  /// The name the calls of the function write: the class of a constructor,
  /// the function itself otherwise.
  String? get calledName {
    final function = functions.first;
    return function is ConstructorElement ? function.enclosingElement.name : function.name;
  }

  /// Whether the overrides found so far take the parameters as the fix
  /// writes them.
  bool get isConsistent => true;

  /// Whether the fix can write the parameters once [grow] found them all.
  bool get isWritable => true;

  /// Whether a file of [content] may use the function, so it is read.
  bool mayUse(String content);

  /// Takes in [method], an override of one of [functions], and what it
  /// declares that the fix follows.
  void takeOverride(ExecutableElement method);

  /// Takes in [parameter] when it passes on a parameter the fix rewrites;
  /// whether it was not taken yet.
  bool takeSuperParameter(SuperFormalParameterElement parameter);

  /// The edits of a file of [content].
  ParameterEdits editsIn(String content);

  /// Whether [function] is one of [functions].
  bool isRelated(ExecutableElement? function) => function != null && functions.contains(function.baseElement);

  /// Reads [units] again and again until no override nor `super.`
  /// parameter is left to take in, or until an override breaks
  /// [isConsistent], which is returned.
  bool grow(List<ResolvedUnitResult> units) {
    final finder = _RelatedFinder(this);
    do {
      finder.isChanged = false;
      for (final unit in units) {
        unit.unit.accept(finder);
      }
    } while (finder.isChanged && isConsistent);
    return isConsistent;
  }

  /// Whether [method] overrides one of [functions].
  bool overridesOne(ExecutableElement method) {
    final owner = method.enclosingElement;
    if (owner is! InterfaceElement) return false;
    return functions.any(
      (function) =>
          function is MethodElement &&
          function.name == method.name &&
          owner.allSupertypes.any((type) => type.element == function.enclosingElement),
    );
  }
}

/// Finds the overrides and the `super.` parameters of [related].
final class _RelatedFinder extends RecursiveAstVisitor<void> {
  final RelatedFunctions related;
  bool isChanged = false;

  _RelatedFinder(this.related);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final method = node.declaredFragment?.element;
    if (method != null && !related.isRelated(method) && related.overridesOne(method)) {
      related.takeOverride(method);
      related.functions.add(method.baseElement);
      isChanged = true;
    }
    super.visitMethodDeclaration(node);
  }

  @override
  void visitSuperFormalParameter(SuperFormalParameter node) {
    final parameter = node.declaredFragment?.element;
    if (parameter is SuperFormalParameterElement && related.takeSuperParameter(parameter)) {
      isChanged = true;
    }
    super.visitSuperFormalParameter(node);
  }
}
