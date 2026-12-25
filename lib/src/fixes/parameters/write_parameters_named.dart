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
import 'package:fiber_lint/src/base/fix/text_edit.dart';
import 'package:fiber_lint/src/fixes/parameters/parameter_edits.dart';
import 'package:fiber_lint/src/fixes/parameters/parameter_kind_fix.dart';
import 'package:fiber_lint/src/fixes/parameters/related_functions.dart';

/// The quick fix of `named_parameters_from_two`: writes the positional
/// parameters named, `required` when they were required, as
/// `({required Task task, required int index})` for `(Task task, int index)`,
/// and labels their arguments in every call, as `move(task: task, index: 2)`.
///
/// The fix follows the function through the package: the overrides of the
/// method take the parameters named too, a `super.` parameter that passes
/// to one of them becomes named with it, and the calls of each of them get
/// their labels. It is not offered when an override names a parameter
/// otherwise, since a named parameter keeps one name, when a parameter is
/// private or the wildcard `_`, which a named parameter cannot be, or when
/// a file of the package tears the function off, as `list.sort(compare)`,
/// whose type would no longer match.
final class WriteParametersNamed extends ParameterKindFix {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.writeParametersNamed', DartFixKindPriority.standard, 'Make them named');

  /// The fix for the diagnostic of [context].
  WriteParametersNamed({required super.context}) : super(fixKind: kind);

  @override
  RelatedFunctions? relatedTo(ExecutableElement function) =>
      function.formalParameters.any((parameter) => parameter.isPositional) ? _Related(function) : null;
}

/// The function of the diagnostic, its overrides, which must name its
/// positional parameters alike, and the `super.` parameters that pass one
/// of them on.
final class _Related extends RelatedFunctions {
  final List<FormalParameterElement> superParameters = <FormalParameterElement>[];
  bool _isConsistent = true;

  _Related(super.function);

  /// The names of the positional parameters of the function.
  List<String?> get names => <String?>[
    for (final parameter in functions.first.formalParameters)
      if (parameter.isPositional) parameter.name,
  ];

  @override
  bool get isConsistent => _isConsistent;

  @override
  bool get isWritable => !names.any((name) => name == null || name.startsWith('_'));

  @override
  bool mayUse(String content) {
    final calledName = this.calledName;
    return calledName == null || content.contains(calledName);
  }

  @override
  void takeOverride(ExecutableElement method) {
    final names = <String?>[
      for (final parameter in method.formalParameters)
        if (parameter.isPositional) parameter.name,
    ];
    final expected = this.names;
    for (var index = 0; index < names.length; index++) {
      if (index >= expected.length || names[index] != expected[index]) {
        _isConsistent = false;
      }
    }
  }

  @override
  bool takeSuperParameter(SuperFormalParameterElement parameter) {
    if (!parameter.isPositional ||
        superParameters.contains(parameter.baseElement) ||
        !isMoved(parameter.superConstructorParameter)) {
      return false;
    }
    superParameters.add(parameter.baseElement);
    return true;
  }

  @override
  ParameterEdits editsIn(String content) => _Edits(related: this, content: content);

  bool isMoved(Element? parameter) {
    if (parameter is! FormalParameterElement || !parameter.isPositional) return false;
    final base = parameter.baseElement;
    if (superParameters.contains(base)) return true;
    final owner = base.enclosingElement;
    return owner is ExecutableElement && isRelated(owner);
  }
}

/// Writes the parameters named and labels their arguments.
final class _Edits extends ParameterEdits {
  final _Related related;

  _Edits({required this.related, required String content}) : super(content);

  @override
  bool isMoved(FormalParameter parameter) => related.isMoved(parameter.declaredFragment?.element);

  @override
  String listOf({required List<FormalParameter> all, required List<FormalParameter> moved}) {
    final positional = <String>[
      for (final parameter in all)
        if (parameter.isPositional && !moved.contains(parameter)) textOf(parameter),
    ];
    final named = <String>[
      for (final parameter in all)
        if (moved.contains(parameter) && parameter.isRequiredPositional)
          'required ${textOf(parameter)}'
        else if (moved.contains(parameter) || parameter.isNamed)
          textOf(parameter),
    ];
    return positional.isEmpty ? '{${named.join(', ')}}' : '${positional.join(', ')}, {${named.join(', ')}}';
  }

  @override
  void visitArgumentList(ArgumentList node) {
    for (final argument in node.arguments) {
      if (argument is NamedArgument) continue;
      final parameter = argument.correspondingParameter;
      final name = parameter?.name;
      if (name != null && related.isMoved(parameter)) {
        edits.add(Insertion(offset: argument.offset, text: '$name: '));
      }
    }
    super.visitArgumentList(node);
  }
}
