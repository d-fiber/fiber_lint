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
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/src/analysis/functions/tear_off.dart';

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
final class WriteParameterPositional extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.writeParameterPositional', DartFixKindPriority.standard, 'Make it positional');

  /// The fix for the diagnostic of [context].
  WriteParameterPositional({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final list = node.thisOrAncestorOfType<FormalParameterList>();
    final function = _function(list);
    if (list == null || function == null || function.formalParameters.length != 1) return;
    final parameter = function.formalParameters.single;
    final name = parameter.name;
    if (name == null || !parameter.isNamed) return;
    final units = await _units(function: function, parameter: name);
    final related = _Related(function: function, parameter: parameter);
    related.grow(units);
    final tornOff = TornOffFunctions.of(<CompilationUnit>[for (final unit in units) unit.unit]);
    if (related.functions.any(tornOff.contains)) return;
    await _write(builder: builder, units: units, related: related);
  }

  static ExecutableElement? _function(FormalParameterList? list) => switch (list?.parent) {
    final FunctionExpression expression => expression.declaredFragment?.element,
    final MethodDeclaration method => method.declaredFragment?.element,
    final ConstructorDeclaration constructor => constructor.declaredFragment?.element,
    _ => null,
  };

  /// The resolved files of the package that hold the name of [function] or
  /// of its [parameter], the file of the diagnostic first: any other file
  /// can neither override the function, tear it off, nor give the parameter
  /// by its name.
  Future<List<ResolvedUnitResult>> _units({required ExecutableElement function, required String parameter}) async {
    final units = <ResolvedUnitResult>[unitResult];
    final session = unitResult.session;
    final provider = session.resourceProvider;
    for (final path in session.analysisContext.contextRoot.analyzedFiles()) {
      if (!path.endsWith('.dart') || path == unitResult.path) continue;
      final String content;
      try {
        content = provider.getFile(path).readAsStringSync();
      } on Exception {
        continue;
      }
      final calledName = function is ConstructorElement ? function.enclosingElement.name : function.name;
      if (!content.contains(parameter) && (calledName == null || !content.contains(calledName))) continue;
      final unit = await session.getResolvedUnit(path);
      if (unit is ResolvedUnitResult) {
        units.add(unit);
      }
    }
    return units;
  }

  Future<void> _write({
    required ChangeBuilder builder,
    required List<ResolvedUnitResult> units,
    required _Related related,
  }) async {
    for (final unit in units) {
      final edits = _Edits(related: related, content: unit.content);
      unit.unit.accept(edits);
      if (edits.replacements.isEmpty) continue;
      await builder.addDartFileEdit(unit.path, (builder) {
        for (final replacement in edits.replacements) {
          builder.addSimpleReplacement(replacement.range, replacement.text);
        }
      });
    }
  }
}

/// The functions and parameters that change with one parameter: the
/// overrides of its method and their parameter of the same name, and the
/// `super.` parameters that pass to one of them.
final class _Related {
  final List<ExecutableElement> functions;
  final List<FormalParameterElement> parameters;

  _Related({required ExecutableElement function, required FormalParameterElement parameter})
    : functions = <ExecutableElement>[function.baseElement],
      parameters = <FormalParameterElement>[parameter.baseElement];

  /// Adds what [units] declare that changes with the parameter, until
  /// nothing more is found.
  void grow(List<ResolvedUnitResult> units) {
    final finder = _RelatedFinder(this);
    do {
      finder.isChanged = false;
      for (final unit in units) {
        unit.unit.accept(finder);
      }
    } while (finder.isChanged);
  }

  bool contains(Element? parameter) => parameter != null && parameters.contains(parameter.baseElement);
}

/// Finds the overrides and the `super.` parameters of [_Related].
final class _RelatedFinder extends RecursiveAstVisitor<void> {
  final _Related related;
  bool isChanged = false;

  _RelatedFinder(this.related);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final method = node.declaredFragment?.element;
    if (method != null && !related.functions.contains(method.baseElement) && _overridesOne(method)) {
      related.functions.add(method.baseElement);
      final name = related.parameters.first.name;
      for (final parameter in method.formalParameters) {
        if (parameter.isNamed && parameter.name == name) {
          _add(parameter);
        }
      }
      isChanged = true;
    }
    super.visitMethodDeclaration(node);
  }

  @override
  void visitSuperFormalParameter(SuperFormalParameter node) {
    final parameter = node.declaredFragment?.element;
    if (parameter is SuperFormalParameterElement &&
        parameter.isNamed &&
        related.contains(parameter.superConstructorParameter)) {
      _add(parameter);
    }
    super.visitSuperFormalParameter(node);
  }

  void _add(FormalParameterElement parameter) {
    if (!related.contains(parameter)) {
      related.parameters.add(parameter.baseElement);
      isChanged = true;
    }
  }

  /// Whether [method] has the name of one of the related methods and its
  /// class is a subtype of the class of that one.
  bool _overridesOne(ExecutableElement method) {
    final owner = method.enclosingElement;
    if (owner is! InterfaceElement) return false;
    return related.functions.any(
      (function) =>
          function is MethodElement &&
          function.name == method.name &&
          owner.allSupertypes.any((type) => type.element == function.enclosingElement),
    );
  }
}

/// A text that replaces a range of a file.
final class _Replacement {
  final SourceRange range;
  final String text;

  const _Replacement({required this.range, required this.text});
}

/// The edits of one file: each parameter list that holds a related
/// parameter, written again with it positional, and the label of each
/// argument given to one, removed.
final class _Edits extends RecursiveAstVisitor<void> {
  final _Related related;
  final String content;
  final List<_Replacement> replacements = <_Replacement>[];

  _Edits({required this.related, required this.content});

  @override
  void visitFormalParameterList(FormalParameterList node) {
    final all = node.parameters;
    final moved = <FormalParameter>[
      for (final parameter in all)
        if (parameter.isNamed && related.contains(parameter.declaredFragment?.element)) parameter,
    ];
    if (moved.isNotEmpty) {
      final positional = <String>[
        for (final parameter in all)
          if (parameter.isRequiredPositional) _text(parameter),
        for (final parameter in moved) _positional(parameter),
      ];
      final named = <String>[
        for (final parameter in all)
          if (parameter.isNamed && !moved.contains(parameter)) _text(parameter),
      ];
      final text = named.isEmpty ? positional.join(', ') : '${positional.join(', ')}, {${named.join(', ')}}';
      replacements.add(
        _Replacement(
          range: SourceRange(node.leftParenthesis.end, node.rightParenthesis.offset - node.leftParenthesis.end),
          text: text,
        ),
      );
    }
    super.visitFormalParameterList(node);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    if (related.contains(node.correspondingParameter)) {
      var end = node.colon.end;
      while (end < content.length && content[end].trim().isEmpty) {
        end++;
      }
      replacements.add(_Replacement(range: SourceRange(node.name.offset, end - node.name.offset), text: ''));
    }
    super.visitNamedArgument(node);
  }

  String _text(FormalParameter parameter) => content.substring(parameter.offset, parameter.end);

  /// [parameter] without `required` nor a default value, which a required
  /// positional parameter cannot have.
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
