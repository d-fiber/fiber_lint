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
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_lint/src/analysis/members/inherited_member.dart';
import 'package:fiber_lint/src/analysis/members/serialized_field.dart';

/// The name a declaration introduces, with the type it gives, as the rules
/// on the words of names read it: a class, a mixin, an enum and its values,
/// an extension, an extension type, a typedef, a method, a function, a
/// named constructor, a field, a variable and a parameter.
///
/// ```dart
/// final declared = declaredNameOf(node);
/// if (declared == null || declared.isImposed) return;
/// rule.reportAtToken(declared.name);
/// ```
final class DeclaredName {
  /// The token of the name.
  final Token name;

  /// The type the declaration gives: what a function or a getter returns,
  /// the type of a variable or a parameter, `null` for a type or a
  /// constructor.
  final DartType? type;

  /// Whether the name is chosen elsewhere: a member that overrides another
  /// one and the parameters of such a member, an `external` declaration, a
  /// field of a `@Json` model, a `@Table`, a `@DatabaseView` or a `@Job`,
  /// whose name is a key of the data, and the variable of `:final name` in a
  /// pattern, named after the getter it reads.
  final bool isImposed;

  const DeclaredName._({required this.name, required this.type, this.isImposed = false});
}

/// The name that [node] declares, or `null` when it declares none, as an
/// unnamed constructor or extension.
///
/// ```dart
/// final declared = declaredNameOf(node);
/// if (declared == null || declared.isImposed) return;
/// ```
DeclaredName? declaredNameOf(AstNode node) => switch (node) {
  ClassDeclaration() => DeclaredName._(name: node.namePart.typeName, type: null),
  MixinDeclaration() => DeclaredName._(name: node.name, type: null),
  EnumDeclaration() => DeclaredName._(name: node.namePart.typeName, type: null),
  EnumConstantDeclaration() => DeclaredName._(name: node.name, type: null),
  ExtensionDeclaration(:final name?) => DeclaredName._(name: name, type: null),
  ExtensionTypeDeclaration() => DeclaredName._(name: node.namePart.typeName, type: null),
  TypeAlias() => DeclaredName._(name: node.name, type: null),
  ConstructorDeclaration(:final name?) => DeclaredName._(
    name: name,
    type: null,
    isImposed: node.externalKeyword != null,
  ),
  MethodDeclaration() => DeclaredName._(
    name: node.name,
    type: node.declaredFragment?.element.returnType,
    isImposed: node.externalKeyword != null || overridesInherited(node.declaredFragment?.element),
  ),
  FunctionDeclaration() => DeclaredName._(
    name: node.name,
    type: node.declaredFragment?.element.returnType,
    isImposed: node.externalKeyword != null,
  ),
  VariableDeclaration() => _variable(node),
  DeclaredIdentifier() => DeclaredName._(name: node.name, type: node.declaredFragment?.element.type),
  DeclaredVariablePattern() => DeclaredName._(
    name: node.name,
    type: node.declaredFragment?.element.type,
    isImposed: isGetterShorthand(node),
  ),
  RegularFormalParameter(:final name?) => DeclaredName._(
    name: name,
    type: node.declaredFragment?.element.type,
    isImposed: _isImposedParameter(node),
  ),
  _ => null,
};

/// Whether [node] is written `:final name`, named after the getter it reads.
bool isGetterShorthand(DeclaredVariablePattern node) {
  final parent = node.parent;
  return parent is PatternField && parent.name != null && parent.name?.name == null;
}

DeclaredName _variable(VariableDeclaration node) {
  final element = node.declaredFragment?.element;
  final declaration = node.parent?.parent;
  final isExternal = switch (declaration) {
    FieldDeclaration() => declaration.externalKeyword != null,
    TopLevelVariableDeclaration() => declaration.externalKeyword != null,
    _ => false,
  };
  return DeclaredName._(
    name: node.name,
    type: element?.type,
    isImposed: isExternal || overridesInherited(element) || isSerializedField(element),
  );
}

bool _isImposedParameter(RegularFormalParameter node) {
  final owner = node.thisOrAncestorOfType<FormalParameterList>()?.parent;
  return switch (owner) {
    FunctionExpression(:final parent) when parent is FunctionDeclaration => parent.externalKeyword != null,
    MethodDeclaration() => owner.externalKeyword != null || overridesInherited(owner.declaredFragment?.element),
    ConstructorDeclaration() => owner.externalKeyword != null,
    _ => false,
  };
}
