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
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_lint/src/analysis/members/inherited_member.dart';
import 'package:fiber_lint/src/analysis/names/boolean_name.dart';

/// The declarations that name a boolean, as `boolean_name_is` reads them.
///
/// A value is named: a field, a variable, a getter or a parameter of type
/// `bool`, or one that holds a `bool` that changes, such as
/// `Observable<bool>`. A function or a method that takes parameters asks a
/// question or does something, as `contains(task)`, and is left alone.
///
/// ```dart
/// final name = BooleanDeclaration.misnamed(node);
/// if (name != null) rule.reportAtToken(name);
/// ```
///
/// A name chosen elsewhere is left alone too: a member that overrides
/// another one and its parameters, an `external` member, a setter's
/// parameter, a parameter of a closure whose type the call gives, the
/// classes of a Pigeon file, which the native code reads under their names,
/// and the fields of a `@Json` model, a `@Table`, a `@DatabaseView` or a
/// `@Job`, whose names are the keys of the data they write.
// ignore: avoid_classes_with_only_static_members
abstract final class BooleanDeclaration {
  /// The wildcard, a name that is not read.
  static const String wildcard = '_';

  /// The annotations of the classes whose fields are written to the disk or
  /// sent under their names: a JSON model, a table, a view and a job.
  static const List<String> serializingAnnotations = <String>['Json', 'Table', 'DatabaseView', 'Job'];

  /// The name of the boolean that [node] declares, when it is not named
  /// with `is` in the affirmative, or `null`.
  static Token? misnamed(AstNode node) {
    final name = _name(node);
    if (name == null || name.lexeme == wildcard || BooleanName(name.lexeme).isWellNamed) {
      return null;
    }
    return name;
  }

  /// Whether [unit] describes a native API for Pigeon, whose names the
  /// native code reads.
  static bool isPigeonInput(CompilationUnit unit) => unit.directives.any(
    (directive) => directive is ImportDirective && (directive.uri.stringValue ?? '').startsWith('package:pigeon/'),
  );

  static Token? _name(AstNode node) => switch (node) {
    VariableDeclaration() => _variable(node),
    DeclaredIdentifier() => _typed(name: node.name, type: node.declaredFragment?.element.type),
    DeclaredVariablePattern() when !_isGetterShorthand(node) => _typed(
      name: node.name,
      type: node.declaredFragment?.element.type,
    ),
    RegularFormalParameter() => _parameter(node),
    MethodDeclaration() when node.isGetter && node.externalKeyword == null => _member(node),
    FunctionDeclaration() when node.isGetter && node.externalKeyword == null => _typed(
      name: node.name,
      type: node.declaredFragment?.element.returnType,
    ),
    _ => null,
  };

  /// Whether [node] is written `:final dirty`, where the name is the one of
  /// the getter it reads, reported at the getter itself.
  static bool _isGetterShorthand(DeclaredVariablePattern node) {
    final parent = node.parent;
    return parent is PatternField && parent.name != null && parent.name?.name == null;
  }

  static Token? _variable(VariableDeclaration node) {
    final element = node.declaredFragment?.element;
    final declaration = node.parent?.parent;
    final isExternal = switch (declaration) {
      FieldDeclaration() => declaration.externalKeyword != null,
      TopLevelVariableDeclaration() => declaration.externalKeyword != null,
      _ => false,
    };
    if (isExternal || InheritedMember.overrides(element) || _isSerialized(element)) return null;
    return _typed(name: node.name, type: element?.type);
  }

  /// Whether [element] is a field of a class whose fields are kept or sent
  /// under their names, so that a new name would change the data.
  static bool _isSerialized(Element? element) {
    final owner = element?.enclosingElement;
    if (element is! FieldElement || owner == null) return false;
    return owner.metadata.annotations.any((annotation) {
      final annotationElement = annotation.element;
      final name = annotationElement is ConstructorElement
          ? annotationElement.enclosingElement.name
          : annotationElement?.name;
      return serializingAnnotations.contains(name);
    });
  }

  static Token? _member(MethodDeclaration node) {
    final element = node.declaredFragment?.element;
    if (InheritedMember.overrides(element)) return null;
    return _typed(name: node.name, type: element?.returnType);
  }

  static Token? _parameter(RegularFormalParameter node) {
    final name = node.name;
    if (name == null || node.functionTypedSuffix != null) return null;
    final owner = node.thisOrAncestorOfType<FormalParameterList>()?.parent;
    final isImposed = switch (owner) {
      FunctionExpression(:final parent) when parent is FunctionDeclaration => parent.externalKeyword != null,
      FunctionExpression() => node.type == null,
      MethodDeclaration() =>
        owner.isSetter || owner.externalKeyword != null || InheritedMember.overrides(owner.declaredFragment?.element),
      ConstructorDeclaration() => owner.externalKeyword != null,
      _ => false,
    };
    if (isImposed) return null;
    return _typed(name: name, type: node.declaredFragment?.element.type);
  }

  static Token? _typed({required Token name, required DartType? type}) => BooleanName.holdsBoolean(type) ? name : null;
}
