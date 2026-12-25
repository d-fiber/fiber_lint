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
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/src/analysis/names/boolean_name.dart';

/// The quick fix of `boolean_name_is`: puts `is` first in the name of a
/// boolean, as `isEnabled` for `enabled`, at its declaration and at its
/// uses in the same file.
///
/// The uses follow the boolean through the file: `this.enabled` and
/// `super.enabled` in a constructor, `enabled: true` in a call, an override
/// of the getter in a subclass, a `[enabled]` in a comment. A use in another
/// file is renamed with the rename of the editor, which is why the fix is
/// offered in the editor only: the fix command leaves the name, as it may need
/// another word, as `isDoneShown` rather than `isShowDone`. A negative name
/// is renamed by hand, with its reads, and so is a name whose new one is
/// already taken in the file, the class or the library, which the rename
/// would hide or collide with.
final class RenameBoolean extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.renameBoolean', DartFixKindPriority.standard, "Rename to '{0}'");

  String _renamed = '';

  /// The fix for the diagnostic of [context].
  RenameBoolean({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  List<String> get fixArguments => <String>[_renamed];

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    if (applyingBulkFixes) return;
    final element = _declaredElement(node);
    final name = element?.name;
    if (element == null || name == null) return;
    final renamed = BooleanName(name).renamed;
    if (renamed == null || _isTaken(renamed)) return;
    final elements = _Elements.of(unit: unitResult.unit, element: element);
    final tokens = _Uses(elements);
    unitResult.unit.accept(tokens);
    _renamed = renamed;
    await builder.addDartFileEdit(file, (builder) {
      for (final token in tokens.names) {
        builder.addSimpleReplacement(SourceRange(token.offset, token.length), renamed);
      }
    });
  }

  /// Whether [renamed] already names something the boolean would hide or
  /// collide with: a declaration or a use in the file, a member of the
  /// class of the boolean or of its supertypes, or a name of the library
  /// and its imports.
  bool _isTaken(String renamed) {
    final scope = unitResult.libraryFragment.scope.lookup(renamed);
    if (scope.getter != null || scope.setter != null) return true;
    for (Token? token = unitResult.unit.beginToken; token != null && !token.isEof; token = token.next) {
      if (token.lexeme == renamed) return true;
    }
    final owner = node.thisOrAncestorOfType<CompilationUnitMember>()?.declaredFragment?.element;
    if (owner is! InterfaceElement) return false;
    return <InterfaceType>[owner.thisType, ...owner.allSupertypes].any(
      (type) => type.getGetter(renamed) != null || type.getSetter(renamed) != null || type.getMethod(renamed) != null,
    );
  }

  static Element? _declaredElement(AstNode? node) {
    for (var current = node; current != null; current = current.parent) {
      switch (current) {
        case VariableDeclaration():
          return current.declaredFragment?.element;
        case FormalParameter():
          return current.declaredFragment?.element;
        case MethodDeclaration():
          return current.declaredFragment?.element;
        case FunctionDeclaration():
          return current.declaredFragment?.element;
        case DeclaredIdentifier():
          return current.declaredFragment?.element;
        case DeclaredVariablePattern():
          return current.declaredFragment?.element;
        case Statement():
        case CompilationUnitMember():
        case ClassMember():
          return null;
      }
    }
    return null;
  }
}

/// The elements renamed with a boolean: its getter and its setter, the
/// `this.` and `super.` parameters that stand for it, and the members of
/// the file that override it.
final class _Elements extends RecursiveAstVisitor<void> {
  final List<Element> elements;
  bool _isChanged = false;

  _Elements(this.elements);

  /// The elements of [unit] renamed with [element].
  static List<Element> of({required CompilationUnit unit, required Element element}) {
    final visitor = _Elements(<Element>[]).._add(element);
    do {
      visitor._isChanged = false;
      unit.accept(visitor);
    } while (visitor._isChanged);
    return visitor.elements;
  }

  @override
  void visitFieldFormalParameter(FieldFormalParameter node) {
    final element = node.declaredFragment?.element;
    if (element is FieldFormalParameterElement && _contains(element.field)) {
      _add(element);
    }
    super.visitFieldFormalParameter(node);
  }

  @override
  void visitSuperFormalParameter(SuperFormalParameter node) {
    final element = node.declaredFragment?.element;
    if (element is SuperFormalParameterElement && _contains(element.superConstructorParameter)) {
      _add(element);
    }
    super.visitSuperFormalParameter(node);
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element is FieldElement && _overridesOne(element)) {
      _add(element);
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element is PropertyAccessorElement && _overridesOne(element)) {
      _add(element);
    }
    super.visitMethodDeclaration(node);
  }

  /// Whether [member] has the name of one of [elements] and its class is a
  /// subtype of the class of that one.
  bool _overridesOne(Element member) {
    final owner = member.enclosingElement;
    if (owner is! InterfaceElement) return false;
    return elements.any(
      (element) =>
          element.name == member.name &&
          element.enclosingElement is InterfaceElement &&
          owner.allSupertypes.any((type) => type.element == element.enclosingElement),
    );
  }

  bool _contains(Element? element) => element != null && elements.contains(element.baseElement);

  void _add(Element element) {
    final related = <Element?>[
      element,
      if (element is PropertyInducingElement) ...<Element?>[element.getter, element.setter],
      if (element is PropertyAccessorElement) element.variable,
      if (element is GetterElement) element.correspondingSetter,
      if (element is SetterElement) element.correspondingGetter,
    ];
    for (final candidate in related) {
      final base = candidate?.baseElement;
      if (base != null && !elements.contains(base)) {
        elements.add(base);
        _isChanged = true;
        if (base != element) _add(base);
      }
    }
  }
}

/// The names in a file that declare or use one of [elements].
final class _Uses extends RecursiveAstVisitor<void> {
  final List<Element> elements;
  final List<Token> names = <Token>[];

  _Uses(this.elements);

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    _declares(name: node.name, element: node.declaredFragment?.element);
    super.visitVariableDeclaration(node);
  }

  @override
  void visitRegularFormalParameter(RegularFormalParameter node) {
    _declares(name: node.name, element: node.declaredFragment?.element);
    super.visitRegularFormalParameter(node);
  }

  @override
  void visitFieldFormalParameter(FieldFormalParameter node) {
    _declares(name: node.name, element: node.declaredFragment?.element);
    super.visitFieldFormalParameter(node);
  }

  @override
  void visitSuperFormalParameter(SuperFormalParameter node) {
    _declares(name: node.name, element: node.declaredFragment?.element);
    super.visitSuperFormalParameter(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _declares(name: node.name, element: node.declaredFragment?.element);
    super.visitMethodDeclaration(node);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _declares(name: node.name, element: node.declaredFragment?.element);
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitDeclaredIdentifier(DeclaredIdentifier node) {
    _declares(name: node.name, element: node.declaredFragment?.element);
    super.visitDeclaredIdentifier(node);
  }

  @override
  void visitDeclaredVariablePattern(DeclaredVariablePattern node) {
    _declares(name: node.name, element: node.declaredFragment?.element);
    super.visitDeclaredVariablePattern(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final target = switch (node.leftHandSide) {
      SimpleIdentifier(:final token) => token,
      PrefixedIdentifier(:final identifier) => identifier.token,
      PropertyAccess(:final propertyName) => propertyName.token,
      _ => null,
    };
    if (target != null && (_isRenamed(node.writeElement) || _isRenamed(node.readElement))) {
      _add(target);
    }
    super.visitAssignmentExpression(node);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    if (_isRenamed(node.correspondingParameter)) {
      _add(node.name);
    }
    super.visitNamedArgument(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (_isRenamed(node.element)) {
      _add(node.token);
    }
    super.visitSimpleIdentifier(node);
  }

  void _declares({required Token? name, required Element? element}) {
    if (name != null && _isRenamed(element)) {
      _add(name);
    }
  }

  bool _isRenamed(Element? element) => element != null && elements.contains(element.baseElement);

  void _add(Token token) {
    if (!names.any((name) => name.offset == token.offset)) {
      names.add(token);
    }
  }
}
