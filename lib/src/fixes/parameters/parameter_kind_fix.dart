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
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:fiber_lint/src/analysis/functions/tear_off.dart';
import 'package:fiber_lint/src/base/fix/quick_fix.dart';
import 'package:fiber_lint/src/fixes/parameters/related_functions.dart';

/// A quick fix that changes how the parameters of a function are passed,
/// positional or named, in its declaration, its overrides and every call
/// of the package.
///
/// Each kind says which functions it follows, with [relatedTo]; the fix
/// reads the files that may use them, grows them with their overrides,
/// and is not offered when a file tears one of them off, whose type would
/// no longer match.
abstract class ParameterKindFix extends AutomaticFix {
  /// The fix of kind [fixKind] for the diagnostic of [context].
  ParameterKindFix({required super.context, required super.fixKind});

  /// The functions of the fix for [function], or null when it does not
  /// apply to it.
  RelatedFunctions? relatedTo(ExecutableElement function);

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final function = _functionOf(node.thisOrAncestorOfType<FormalParameterList>());
    final related = function == null ? null : relatedTo(function);
    if (related == null) return;
    final units = await _unitsUsing(related);
    if (!related.grow(units) || !related.isWritable) return;
    final tornOff = TornOffFunctions.of(<CompilationUnit>[for (final unit in units) unit.unit]);
    if (related.functions.any(tornOff.contains)) return;
    for (final unit in units) {
      final edits = related.editsIn(unit.content);
      unit.unit.accept(edits);
      if (edits.edits.isEmpty) continue;
      await builder.addDartFileEdit(unit.path, (builder) {
        for (final edit in edits.edits) {
          edit.writeTo(builder);
        }
      });
    }
  }

  static ExecutableElement? _functionOf(FormalParameterList? list) => switch (list?.parent) {
    final FunctionExpression expression => expression.declaredFragment?.element,
    final MethodDeclaration method => method.declaredFragment?.element,
    final ConstructorDeclaration constructor => constructor.declaredFragment?.element,
    _ => null,
  };

  /// The file of the diagnostic, then the files of the package that may
  /// use the functions of [related].
  Future<List<ResolvedUnitResult>> _unitsUsing(RelatedFunctions related) async {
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
      if (!related.mayUse(content)) continue;
      final unit = await session.getResolvedUnit(path);
      if (unit is ResolvedUnitResult) {
        units.add(unit);
      }
    }
    return units;
  }
}
