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
import 'package:analyzer/dart/element/type.dart';

/// A class that mixes in `Parity` of fiber_parity, with the fields its `props` should name and those it
/// does name.
///
/// The rules `parity_missing_prop` and `parity_unknown_prop` report
/// what differs, and the fix `WriteParityProps` writes the method again:
///
/// ```dart
/// final parity = ParityClass.of(classDeclaration);
/// for (final field in parity?.missing ?? const <FieldElement>[]) {
///   print(field.name);
/// }
/// ```
final class ParityClass {
  /// The declaration of the class.
  final ClassDeclaration declaration;

  /// The element of the class.
  final ClassElement element;

  /// The `props` the class declares, or `null` when it inherits it.
  final MethodDeclaration? props;

  /// The fields declared by the class that `props` should name, in their
  /// order.
  final List<FieldElement> ownFields;

  /// The fields declared by the superclasses that mix in `Parity` too, the
  /// topmost first, that `props` names when it does not call
  /// `super.props`.
  final List<FieldElement> inheritedFields;

  /// Whether a superclass below `Parity` declares a `props` with a body,
  /// which `super.props(props)` calls.
  final bool isSuperclassWithProps;

  /// Whether [props] calls `super.props`.
  final bool isCallingSuper;

  /// Each `props.value(name: 'name', value: value)` of [props], in order,
  /// or `props.value('name', value)` of fiber_parity 2.
  final List<WrittenProp> written;

  /// Whether `ParityProps.value` of the fiber_parity the package resolves
  /// takes its name and its value by name, as fiber_parity 3 does:
  /// `props.value(name: 'id', value: id)`. fiber_parity 2 takes them in
  /// order, `props.value('id', id)`.
  final bool isValueNamed;

  /// The name of the library of `Parity`.
  static const String library = 'package:fiber_parity/';

  const ParityClass._({
    required this.declaration,
    required this.element,
    required this.props,
    required this.ownFields,
    required this.inheritedFields,
    required this.isSuperclassWithProps,
    required this.isCallingSuper,
    required this.written,
    required this.isValueNamed,
  });

  /// The class of [declaration] when it mixes in `Parity`, or `null`.
  static ParityClass? of(ClassDeclaration declaration) {
    final fragment = declaration.declaredFragment;
    final element = fragment?.element;
    if (element == null || !_isParity(element)) return null;
    final props = _propsOf(declaration);
    final inherited = <FieldElement>[];
    var isSuperclassWithProps = false;
    for (final superclass in _paritySuperclasses(element)) {
      inherited.insertAll(0, _comparedFields(superclass));
      final method = superclass.getMethod('props');
      if (method != null && !method.isAbstract) isSuperclassWithProps = true;
    }
    final body = props?.body;
    return ParityClass._(
      declaration: declaration,
      element: element,
      props: props,
      ownFields: _comparedFields(element),
      inheritedFields: inherited,
      isSuperclassWithProps: isSuperclassWithProps,
      isCallingSuper: body != null && _callsSuper(body),
      written: body == null ? const <WrittenProp>[] : WrittenProp.allIn(body),
      isValueNamed: _isValueNamed(element),
    );
  }

  /// Whether `ParityProps.value`, read from the `props` of the `Parity` that
  /// [element] mixes in, takes named parameters; `true` when it cannot be
  /// read.
  static bool _isValueNamed(ClassElement element) {
    final parity = element.allSupertypes.where(_isParityType).firstOrNull;
    final props = parity?.element.getMethod('props')?.formalParameters.firstOrNull?.type;
    if (props is! InterfaceType) return true;
    final first = props.element.getMethod('value')?.formalParameters.firstOrNull;
    return first == null || first.isNamed;
  }

  /// Whether the code of the class cannot name [field], a private field
  /// of a superclass declared in another library.
  bool isHidden(FieldElement field) => field.isPrivate && field.library != element.library;

  /// Whether a superclass declares a field that the class cannot name, so
  /// that only `super.props(props)` gives it.
  bool get hasHiddenInheritedFields => inheritedFields.any(isHidden);

  /// Whether [field] carries `@ParityIgnore()`.
  static bool isIgnored(FieldElement field) => field.metadata.annotations.any((annotation) {
    final constructor = annotation.element;
    if (constructor is! ConstructorElement) return false;
    final owner = constructor.enclosingElement;
    return owner.name == 'ParityIgnore' && owner.library.uri.toString().startsWith(library);
  });

  /// The fields that `props` should name and does not, those of the class
  /// first.
  ///
  /// A class that inherits its `props` only owes its own fields; one that
  /// calls `super.props` too; any other one owes those of its superclasses
  /// that mix in `Parity` as well.
  List<FieldElement> get missing {
    if (props == null && !isSuperclassWithProps) return const <FieldElement>[];
    final isInheriting = props == null || isCallingSuper && isSuperclassWithProps;
    final named = <FieldElement>{
      for (final prop in written)
        if (prop.field case final FieldElement field) field.baseElement,
    };
    return <FieldElement>[
      for (final field in <FieldElement>[...ownFields, if (!isInheriting) ...inheritedFields])
        if (!named.contains(field.baseElement)) field,
    ];
  }

  /// The props of [props] that do not name a field as they should, with
  /// what is wrong with each.
  List<UnknownProp> get unknown {
    final seen = <FieldElement>{};
    final unknown = <UnknownProp>[];
    for (final prop in written) {
      final field = prop.field?.baseElement;
      final problem = switch (field) {
        null => UnknownPropProblem.notAField,
        _ when isIgnored(field) => UnknownPropProblem.ignored,
        _ when !seen.add(field) => UnknownPropProblem.repeated,
        _ when !prop.hasNameOf(field) => UnknownPropProblem.otherName,
        _ => null,
      };
      if (problem != null) {
        unknown.add(UnknownProp(prop: prop, problem: problem));
      }
    }
    return unknown;
  }

  static bool _isParity(InterfaceElement element) => element.allSupertypes.any(_isParityType);

  static bool _isParityType(InterfaceType type) =>
      type.element.name == 'Parity' && type.element.library.uri.toString().startsWith(library);

  /// The superclasses of [element] that mix in `Parity` themselves, the
  /// nearest first.
  static List<InterfaceElement> _paritySuperclasses(ClassElement element) {
    final superclasses = <InterfaceElement>[];
    var type = element.supertype;
    while (type != null && !_isParityType(type) && _isParity(type.element)) {
      superclasses.add(type.element);
      type = type.element.supertype;
    }
    return superclasses;
  }

  /// The instance fields [element] declares, without those marked
  /// `@ParityIgnore()`.
  static List<FieldElement> _comparedFields(InterfaceElement element) => <FieldElement>[
    for (final field in element.fields)
      if (!field.isStatic && (field.isOriginDeclaration || field.isOriginDeclaringFormalParameter) && !isIgnored(field))
        field,
  ];

  static MethodDeclaration? _propsOf(ClassDeclaration declaration) {
    for (final member in declaration.body.members) {
      if (member is MethodDeclaration &&
          !member.isStatic &&
          !member.isGetter &&
          !member.isSetter &&
          member.name.lexeme == 'props') {
        return member;
      }
    }
    return null;
  }

  static bool _callsSuper(FunctionBody body) {
    final finder = _SuperPropsFinder();
    body.accept(finder);
    return finder.isFound;
  }
}

/// One `props.value(name: 'name', value: value)` of a `props` method.
final class WrittenProp {
  /// The call, `props.value(name: 'name', value: value)` or
  /// `..value(name: 'name', value: value)`, or the same calls of fiber_parity
  /// 2 with the name and the value in order.
  final MethodInvocation node;

  /// The name given, or `null` when it is not a literal text.
  final String? name;

  /// The field the value reads, or `null` when it reads something else.
  final FieldElement? field;

  /// A prop of [node].
  const WrittenProp({required this.node, required this.name, required this.field});

  /// Every prop written in [body], in order.
  static List<WrittenProp> allIn(AstNode body) {
    final collector = _PropsCollector();
    body.accept(collector);
    return collector.props;
  }

  /// Whether [name] is the name of [field], with or without its leading
  /// underscore.
  bool hasNameOf(FieldElement field) {
    final fieldName = field.name ?? '';
    return name == fieldName || fieldName.startsWith('_') && name == fieldName.substring(1);
  }

  /// The prop of [node] when it calls `value` of a `ParityProps`, or
  /// `null`.
  static WrittenProp? of(MethodInvocation node) {
    if (node.methodName.name != 'value') return null;
    final type = node.realTarget?.staticType;
    if (type is! InterfaceType || type.element.name != 'ParityProps') {
      return null;
    }
    final arguments = node.argumentList.arguments;
    if (arguments.length != 2) return null;
    final name = _argument(arguments: arguments, label: 'name', position: 0);
    final value = _argument(arguments: arguments, label: 'value', position: 1);
    if (value == null) return null;
    return WrittenProp(node: node, name: name is SimpleStringLiteral ? name.value : null, field: _fieldRead(value));
  }

  /// The argument labelled [label] of [arguments], as fiber_parity 3 takes
  /// it, or the one at [position] when none is labelled, as fiber_parity 2
  /// takes it.
  static Expression? _argument({required List<Argument> arguments, required String label, required int position}) {
    final named = arguments.whereType<NamedArgument>().toList();
    if (named.isEmpty) return arguments[position].argumentExpression;
    return named.where((argument) => argument.name.lexeme == label).firstOrNull?.argumentExpression;
  }

  static FieldElement? _fieldRead(Expression value) {
    final element = switch (value) {
      SimpleIdentifier() => value.element,
      PropertyAccess(target: ThisExpression() || SuperExpression()) => value.propertyName.element,
      _ => null,
    };
    if (element is! PropertyAccessorElement) return null;
    final variable = element.variable;
    if (variable is! FieldElement || variable.isStatic) return null;
    return variable.isOriginDeclaration || variable.isOriginDeclaringFormalParameter ? variable : null;
  }
}

/// What is wrong with an [UnknownProp].
enum UnknownPropProblem {
  /// The value is not a field of the class: a getter, a computation or
  /// anything else.
  notAField,

  /// The field is written a second time.
  repeated,

  /// The field is given under a name other than its own.
  otherName,

  /// The field carries `@ParityIgnore()`.
  ignored,
}

/// A prop of a `props` method that does not name a field as it should.
final class UnknownProp {
  /// The prop.
  final WrittenProp prop;

  /// What is wrong with it.
  final UnknownPropProblem problem;

  /// The [problem] of [prop].
  const UnknownProp({required this.prop, required this.problem});
}

/// Finds a call of `super.props`.
final class _SuperPropsFinder extends RecursiveAstVisitor<void> {
  bool isFound = false;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target is SuperExpression && node.methodName.name == 'props') {
      isFound = true;
    }
    super.visitMethodInvocation(node);
  }
}

/// Collects the props written in a body.
final class _PropsCollector extends RecursiveAstVisitor<void> {
  final List<WrittenProp> props = <WrittenProp>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final prop = WrittenProp.of(node);
    if (prop != null) props.add(prop);
    super.visitMethodInvocation(node);
  }
}
