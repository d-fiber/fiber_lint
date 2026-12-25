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
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/src/base/fix/text_edit.dart';
import 'package:fiber_lint/src/fixes/parameters/parameter_edits.dart';
import 'package:fiber_lint/src/fixes/parameters/parameter_kind_fix.dart';
import 'package:fiber_lint/src/fixes/parameters/related_functions.dart';

/// The quick fix of `single_parameter_positional`: writes the parameter
/// positional, as `(bool isAllowed)` for `({required bool isAllowed})`,
/// and removes its label from every call, as `setMeteredSyncAllowed(true)`.
///
/// The fix follows the parameter through the package: the overrides of the
/// method take it positional too, a `super.` parameter that passes to it
/// becomes positional with it, and the calls of each of them lose their
/// label. It reads the files of the package that name the function or the
/// parameter, so one fix changes every file that would no longer compile,
/// and it is not offered when one of them tears the function off, as
/// `final greet = hello;`, whose type would no longer match.
final class WriteParameterPositional extends ParameterKindFix {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.writeParameterPositional', DartFixKindPriority.standard, 'Make it positional');

  /// The fix for the diagnostic of [context].
  WriteParameterPositional({required super.context}) : super(fixKind: kind);

  @override
  RelatedFunctions? relatedTo(ExecutableElement function) {
    if (function.formalParameters.length != 1) return null;
    final parameter = function.formalParameters.single;
    final name = parameter.name;
    if (name == null || !parameter.isNamed) return null;
    return _Related(function: function, parameter: parameter, name: name);
  }
}

/// The function of the diagnostic, its overrides, and its named parameter
/// with the ones of the same name they declare or pass on with `super.`.
final class _Related extends RelatedFunctions {
  final List<FormalParameterElement> parameters;
  final String name;

  _Related({required ExecutableElement function, required FormalParameterElement parameter, required this.name})
    : parameters = <FormalParameterElement>[parameter.baseElement],
      super(function);

  @override
  bool mayUse(String content) {
    final calledName = this.calledName;
    return content.contains(name) || (calledName != null && content.contains(calledName));
  }

  @override
  void takeOverride(ExecutableElement method) {
    final name = parameters.first.name;
    for (final parameter in method.formalParameters) {
      if (parameter.isNamed && parameter.name == name) {
        _take(parameter);
      }
    }
  }

  @override
  bool takeSuperParameter(SuperFormalParameterElement parameter) =>
      parameter.isNamed && contains(parameter.superConstructorParameter) && _take(parameter);

  @override
  ParameterEdits editsIn(String content) => _Edits(related: this, content: content);

  bool contains(Element? parameter) => parameter != null && parameters.contains(parameter.baseElement);

  bool _take(FormalParameterElement parameter) {
    if (contains(parameter)) return false;
    parameters.add(parameter.baseElement);
    return true;
  }
}

/// Writes the parameter positional and takes the label off its arguments.
final class _Edits extends ParameterEdits {
  final _Related related;

  _Edits({required this.related, required String content}) : super(content);

  @override
  bool isMoved(FormalParameter parameter) => parameter.isNamed && related.contains(parameter.declaredFragment?.element);

  @override
  String listOf({required List<FormalParameter> all, required List<FormalParameter> moved}) {
    final positional = <String>[
      for (final parameter in all)
        if (parameter.isRequiredPositional) textOf(parameter),
      for (final parameter in moved) _positional(parameter),
    ];
    final named = <String>[
      for (final parameter in all)
        if (parameter.isNamed && !moved.contains(parameter)) textOf(parameter),
    ];
    return named.isEmpty ? positional.join(', ') : '${positional.join(', ')}, {${named.join(', ')}}';
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    if (related.contains(node.correspondingParameter)) {
      var end = node.colon.end;
      while (end < content.length && content[end].trim().isEmpty) {
        end++;
      }
      edits.add(Replacement(range: SourceRange(node.name.offset, end - node.name.offset), text: ''));
    }
    super.visitNamedArgument(node);
  }

  /// [parameter] without `required` nor its default value.
  String _positional(FormalParameter parameter) {
    final end = parameter.defaultClause?.offset ?? parameter.end;
    var text = content.substring(parameter.offset, end).trimRight();
    final required = parameter.requiredKeyword;
    if (required != null) {
      final start = required.offset - parameter.offset;
      final next = required.next?.offset ?? required.end;
      text = text.replaceRange(start, next - parameter.offset, '');
    }
    return text;
  }
}
