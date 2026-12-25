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
import 'package:analyzer/file_system/file_system.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/src/rules/style/extension_name_suffix.dart';

/// The quick fix of `extension_name_suffix`: adds `Extension` to the name
/// of the extension and to its uses in every file of the package, such as
/// `TasksGetters(state).total` or `show TasksGetters`, part files included.
/// It is not offered when the new name is already taken where the
/// extension is declared.
final class AddExtensionSuffix extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.addExtensionSuffix',
    DartFixKindPriority.standard,
    "Add 'Extension' to the name",
  );

  /// The fix for the diagnostic of [context].
  AddExtensionSuffix({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final declaration = node.thisOrAncestorOfType<ExtensionDeclaration>();
    final name = declaration?.name;
    final element = declaration?.declaredFragment?.element;
    if (name == null) return;
    final renamed = '${name.lexeme}${ExtensionNameSuffix.suffix}';
    final scope = unitResult.libraryFragment.scope.lookup(renamed);
    if (scope.getter != null || scope.setter != null) return;
    for (final unit in await _units(name.lexeme)) {
      final uses = _Uses(element);
      if (element != null) {
        unit.unit.accept(uses);
      }
      final ends = <int>{if (unit.path == file) name.end, ...uses.ends};
      if (ends.isEmpty) continue;
      await builder.addDartFileEdit(unit.path, (builder) {
        for (final offset in ends) {
          builder.addSimpleInsertion(offset, ExtensionNameSuffix.suffix);
        }
      });
    }
  }

  /// The resolved files of the package that hold [name], the file of the
  /// diagnostic first: any other file cannot name the extension.
  Future<List<ResolvedUnitResult>> _units(String name) async {
    final units = <ResolvedUnitResult>[unitResult];
    final session = unitResult.session;
    final provider = session.resourceProvider;
    for (final path in session.analysisContext.contextRoot.analyzedFiles()) {
      if (!path.endsWith('.dart') || path == unitResult.path) continue;
      final String content;
      try {
        content = provider.getFile(path).readAsStringSync();
      } on FileSystemException {
        continue;
      }
      if (!content.contains(name)) continue;
      final unit = await session.getResolvedUnit(path);
      if (unit is ResolvedUnitResult) {
        units.add(unit);
      }
    }
    return units;
  }
}

/// The ends of the names that refer to an extension in a file, as in
/// `TasksGetters(state)`, `TasksGetters.empty` or a `show TasksGetters`.
final class _Uses extends RecursiveAstVisitor<void> {
  final Element? extension;
  final List<int> ends = <int>[];

  _Uses(this.extension);

  @override
  void visitExtensionOverride(ExtensionOverride node) {
    if (node.element == extension) {
      ends.add(node.name.end);
    }
    super.visitExtensionOverride(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.element == extension) {
      ends.add(node.end);
    }
    super.visitSimpleIdentifier(node);
  }
}
