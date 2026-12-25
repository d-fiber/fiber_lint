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
final class WriteParametersNamed extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.writeParametersNamed', DartFixKindPriority.standard, 'Make them named');

  /// The fix for the diagnostic of [context].
  WriteParametersNamed({required super.context});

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
    if (list == null || function == null) return;
    if (!function.formalParameters.any((parameter) => parameter.isPositional)) return;
    final units = await _units(function);
    final related = _Related(function: function);
    if (!related.grow(units)) return;
    if (related.names.any((name) => name == null || name.startsWith('_'))) return;
    final tornOff = TornOffFunctions.of(<CompilationUnit>[for (final unit in units) unit.unit]);
    if (related.functions.any(tornOff.contains)) return;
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

  static ExecutableElement? _function(FormalParameterList? list) => switch (list?.parent) {
    final FunctionExpression expression => expression.declaredFragment?.element,
    final MethodDeclaration method => method.declaredFragment?.element,
    final ConstructorDeclaration constructor => constructor.declaredFragment?.element,
    _ => null,
  };

  /// The resolved files of the package that name [function], or its class
  /// for a constructor, the file of the diagnostic first: any other file
  /// can neither override it nor call it.
  Future<List<ResolvedUnitResult>> _units(ExecutableElement function) async {
    final units = <ResolvedUnitResult>[unitResult];
    final session = unitResult.session;
    final provider = session.resourceProvider;
    final calledName = function is ConstructorElement ? function.enclosingElement.name : function.name;
    for (final path in session.analysisContext.contextRoot.analyzedFiles()) {
      if (!path.endsWith('.dart') || path == unitResult.path) continue;
      final String content;
      try {
        content = provider.getFile(path).readAsStringSync();
      } on Exception {
        continue;
      }
      if (calledName != null && !content.contains(calledName)) continue;
      final unit = await session.getResolvedUnit(path);
      if (unit is ResolvedUnitResult) {
        units.add(unit);
      }
    }
    return units;
  }
}

/// The functions whose positional parameters become named, the overrides
/// of the function among them, and the `super.` parameters that pass to
/// one of their parameters.
final class _Related {
  final List<ExecutableElement> functions;
  final List<FormalParameterElement> superParameters = <FormalParameterElement>[];

  _Related({required ExecutableElement function}) : functions = <ExecutableElement>[function.baseElement];

  /// The names the parameters keep once named.
  List<String?> get names => <String?>[
    for (final parameter in functions.first.formalParameters)
      if (parameter.isPositional) parameter.name,
  ];

  /// Adds what [units] declare that changes with the function, until
  /// nothing more is found. False when an override names a parameter
  /// otherwise.
  bool grow(List<ResolvedUnitResult> units) {
    final finder = _RelatedFinder(this);
    do {
      finder.isChanged = false;
      for (final unit in units) {
        unit.unit.accept(finder);
      }
    } while (finder.isChanged && finder.isConsistent);
    return finder.isConsistent;
  }

  bool isRelated(ExecutableElement? function) => function != null && functions.contains(function.baseElement);

  /// Whether [parameter] becomes named: a positional parameter of a
  /// related function, or a `super.` parameter that passes to one.
  bool isMoved(Element? parameter) {
    if (parameter is! FormalParameterElement || !parameter.isPositional) return false;
    final base = parameter.baseElement;
    if (superParameters.contains(base)) return true;
    final owner = base.enclosingElement;
    return owner is ExecutableElement && isRelated(owner);
  }
}

/// Finds the overrides and the `super.` parameters of [_Related].
final class _RelatedFinder extends RecursiveAstVisitor<void> {
  final _Related related;
  bool isChanged = false;
  bool isConsistent = true;

  _RelatedFinder(this.related);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final method = node.declaredFragment?.element;
    if (method != null && !related.isRelated(method) && _overridesOne(method)) {
      final names = <String?>[
        for (final parameter in method.formalParameters)
          if (parameter.isPositional) parameter.name,
      ];
      final expected = related.names;
      for (var index = 0; index < names.length; index++) {
        if (index >= expected.length || names[index] != expected[index]) {
          isConsistent = false;
        }
      }
      related.functions.add(method.baseElement);
      isChanged = true;
    }
    super.visitMethodDeclaration(node);
  }

  @override
  void visitSuperFormalParameter(SuperFormalParameter node) {
    final parameter = node.declaredFragment?.element;
    if (parameter is SuperFormalParameterElement &&
        parameter.isPositional &&
        !related.superParameters.contains(parameter.baseElement) &&
        related.isMoved(parameter.superConstructorParameter)) {
      related.superParameters.add(parameter.baseElement);
      isChanged = true;
    }
    super.visitSuperFormalParameter(node);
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

/// The edits of one file: each parameter list that holds a moved
/// parameter, written again with it named, and a label before each
/// argument given to one.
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
        if (related.isMoved(parameter.declaredFragment?.element)) parameter,
    ];
    if (moved.isNotEmpty) {
      final positional = <String>[
        for (final parameter in all)
          if (parameter.isPositional && !moved.contains(parameter)) _text(parameter),
      ];
      final named = <String>[
        for (final parameter in all)
          if (moved.contains(parameter) && parameter.isRequiredPositional)
            'required ${_text(parameter)}'
          else if (moved.contains(parameter) || parameter.isNamed)
            _text(parameter),
      ];
      final text = positional.isEmpty ? '{${named.join(', ')}}' : '${positional.join(', ')}, {${named.join(', ')}}';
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
  void visitArgumentList(ArgumentList node) {
    for (final argument in node.arguments) {
      if (argument is NamedArgument) continue;
      final parameter = argument.correspondingParameter;
      final name = parameter?.name;
      if (name != null && related.isMoved(parameter)) {
        replacements.add(_Replacement(range: SourceRange(argument.offset, 0), text: '$name: '));
      }
    }
    super.visitArgumentList(node);
  }

  String _text(FormalParameter parameter) => content.substring(parameter.offset, parameter.end);
}
