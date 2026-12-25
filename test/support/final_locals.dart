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
import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

/// A stand-in for `prefer_final_locals` of Dart, so a test runs the quick
/// fixes of a rule on what `dart analyze` reports, with no plugin to load:
///
/// ```dart
/// LintFixer(
///   directory: directory,
///   lints: <Lint>[Lint(rule: FinalLocals(), fixes: <FixFactory>[MakeFinal.new])],
/// );
/// ```
final class FinalLocals extends AnalysisRule {
  /// The diagnostic of the rule.
  static const LintCode code = LintCode('prefer_final_locals', 'This local is never assigned again.');

  /// The rule, named as the lint of Dart.
  FinalLocals() : super(name: 'prefer_final_locals', description: 'A local never assigned again is final.');

  @override
  LintCode get diagnosticCode => code;
}

/// Writes `final` in place of the `var` of a local.
final class MakeFinal extends ResolvedCorrectionProducer {
  /// The kind of the fix.
  static const FixKind kind = FixKind('test.fix.makeFinal', DartFixKindPriority.standard, 'Make it final');

  /// The fix for the diagnostic of [context].
  MakeFinal({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final keyword = node.thisOrAncestorOfType<VariableDeclarationList>()?.keyword;
    if (keyword == null || keyword.lexeme != 'var') return;
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(SourceRange(keyword.offset, keyword.length), 'final');
    });
  }
}

/// A fix that never writes anything, as one whose code moved on.
final class WriteNothing extends ResolvedCorrectionProducer {
  /// The kind of the fix.
  static const FixKind kind = FixKind('test.fix.writeNothing', DartFixKindPriority.standard, 'Write nothing');

  /// The fix for the diagnostic of [context].
  WriteNothing({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {}
}

/// Writes `final` in place of the `var` of a local, and a method named after
/// it at the end of its class, as a fix that extracts code to a helper.
final class MakeFinalWithHelper extends ResolvedCorrectionProducer {
  /// The kind of the fix.
  static const FixKind kind = FixKind('test.fix.makeFinalWithHelper', DartFixKindPriority.standard, 'Add a helper');

  /// The fix for the diagnostic of [context].
  MakeFinalWithHelper({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final list = node.thisOrAncestorOfType<VariableDeclarationList>();
    final keyword = list?.keyword;
    final body = node.thisOrAncestorOfType<ClassDeclaration>()?.body;
    if (list == null || keyword == null || keyword.lexeme != 'var' || body is! BlockClassBody) return;
    final name = list.variables.first.name.lexeme;
    await builder.addDartFileEdit(file, (builder) {
      builder
        ..addSimpleReplacement(SourceRange(keyword.offset, keyword.length), 'final')
        ..addSimpleInsertion(body.rightBracket.offset, '\n  void ${name}Helper() {}\n');
    });
  }
}

/// Writes `vra` in place of the `var` of a local, as a fix that breaks the
/// code it changes.
final class WriteBrokenCode extends ResolvedCorrectionProducer {
  /// The kind of the fix.
  static const FixKind kind = FixKind('test.fix.writeBrokenCode', DartFixKindPriority.standard, 'Break the code');

  /// The fix for the diagnostic of [context].
  WriteBrokenCode({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final keyword = node.thisOrAncestorOfType<VariableDeclarationList>()?.keyword;
    if (keyword == null || keyword.lexeme != 'var') return;
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(SourceRange(keyword.offset, keyword.length), 'vra');
    });
  }
}
