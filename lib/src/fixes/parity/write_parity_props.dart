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

import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/src/analysis/parity/parity_class.dart';
import 'package:fiber_lint/src/base/fix/quick_fix.dart';
import 'package:fiber_lint/src/base/fix/text_edit.dart';

/// The quick fix of `parity_missing_prop` and `parity_unknown_prop`:
/// writes the `props` of the class again.
///
/// The props that give a field under its own name stay where they are, a
/// field given under another name gets its own, what is not a field is
/// removed, and the missing fields are added at the end, those of the
/// superclasses first. A class that keeps the `props` of its superclass
/// gets one that calls `super.props(props)`, and so does a class whose
/// superclass declares a private field in another library, which only the
/// superclass can name. A field named as the parameter of `props` is read
/// with `this.`. The calls of `value` take the name and the value by name,
/// as fiber_parity 3 does, or in order in a package still on fiber_parity 2:
///
/// ```dart
/// @override
/// void props(ParityProps props) {
///   super.props(props);
///   props.value(name: 'color', value: color);
/// }
/// ```
final class WriteParityProps extends AutomaticFix with FileEdits {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.writeParityProps', DartFixKindPriority.standard, 'Write every field in props');

  /// The fix for the diagnostic of [context].
  WriteParityProps({required super.context}) : super(fixKind: kind);

  @override
  List<TextEdit> get edits {
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>();
    if (declaration == null) return const <TextEdit>[];
    final parity = ParityClass.of(declaration);
    final body = declaration.body;
    if (parity == null || body is! BlockClassBody) return const <TextEdit>[];
    final indent = '${_indentOf(declaration.offset)}  ';
    final method = _method(parity: parity, indent: indent);
    final props = parity.props;
    if (props != null) {
      final start = props.metadata.isEmpty
          ? props.firstTokenAfterCommentAndMetadata.offset
          : props.metadata.first.offset;
      return <TextEdit>[Replacement.between(offset: start, end: props.end, text: method)];
    }
    final anchor = _anchor(body);
    return <TextEdit>[
      Insertion(
        offset: anchor?.end ?? body.leftBracket.end,
        text: anchor == null ? '\n$indent$method\n' : '\n\n$indent$method',
      ),
    ];
  }

  /// The text of the new `props`, its first line without [indent].
  String _method({required ParityClass parity, required String indent}) {
    final props = parity.props;
    final parameter = props?.parameters?.parameters.firstOrNull;
    final name = parameter?.name?.lexeme ?? 'props';
    final type = parameter?.type?.toSource() ?? 'ParityProps';
    final isCallingSuper =
        parity.isSuperclassWithProps && (props == null || parity.isCallingSuper || parity.hasHiddenInheritedFields);
    final entries = <String>[
      for (final field in _fields(parity: parity, isCallingSuper: isCallingSuper))
        _entry(
          label: _label(field),
          value: field.name == name ? 'this.${field.name}' : field.name ?? '',
          parity: parity,
        ),
    ];
    final header = '@override\n${indent}void props($type $name)';
    if (isCallingSuper) {
      final lines = <String>[
        '$indent  super.props($name);',
        if (entries.length == 1) '$indent  $name.${entries.single};',
        if (entries.length > 1) '$indent  $name\n${entries.map((entry) => '$indent    ..$entry').join('\n')};',
      ];
      return '$header {\n${lines.join('\n')}\n$indent}';
    }
    if (entries.isEmpty) return '$header {}';
    if (entries.length == 1) return '$header => $name.${entries.single};';
    return '$header => $name\n'
        '${entries.map((entry) => '$indent  ..$entry').join('\n')};';
  }

  /// The call of `value` that gives [value] under [label], with the
  /// parameters of the fiber_parity of the package.
  static String _entry({required String label, required String value, required ParityClass parity}) =>
      parity.isValueNamed ? "value(name: '$label', value: $value)" : "value('$label', $value)";

  /// The fields `props` gives, in their new order.
  static List<FieldElement> _fields({required ParityClass parity, required bool isCallingSuper}) {
    final rejected = <MethodInvocation>{
      for (final unknown in parity.unknown)
        if (unknown.problem != UnknownPropProblem.otherName) unknown.prop.node,
    };
    final fields = <FieldElement>[
      for (final prop in parity.written)
        if (!rejected.contains(prop.node))
          if (prop.field case final FieldElement field) field,
    ];
    final kept = <FieldElement>{for (final field in fields) field.baseElement};
    for (final field in <FieldElement>[if (!isCallingSuper) ...parity.inheritedFields, ...parity.ownFields]) {
      if (!parity.isHidden(field) && kept.add(field.baseElement)) fields.add(field);
    }
    return fields;
  }

  /// The name of [field] in `props`: its own, without a leading underscore.
  static String _label(FieldElement field) {
    final name = field.name ?? '';
    return name.startsWith('_') ? name.substring(1) : name;
  }

  /// The member after which a new `props` goes: the last constructor, or
  /// the last field.
  static ClassMember? _anchor(BlockClassBody body) =>
      body.members.whereType<ConstructorDeclaration>().lastOrNull ??
      body.members.whereType<FieldDeclaration>().lastOrNull;

  /// The spaces at the start of the line of [offset].
  String _indentOf(int offset) {
    final content = unitResult.content;
    final lineStart = content.lastIndexOf('\n', offset - 1) + 1;
    var end = lineStart;
    while (end < content.length && content[end] == ' ') {
      end++;
    }
    return content.substring(lineStart, end);
  }
}
