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
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer_plugin/protocol/protocol_common.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:fiber_lint/src/lint.dart';

/// Runs a quick fix on the diagnostics of a rule, as the fix command does, so a
/// test reads the code it writes:
///
/// ```dart
/// await assertDiagnostics(code, [lint(10, 4)]);
/// expect(await FixRunner(result).fix(ConvertToArrowBody.new), expected);
/// ```
final class FixRunner {
  /// The resolved file whose diagnostics are fixed.
  final ResolvedUnitResult unit;

  /// A runner of the fixes of [unit].
  const FixRunner(this.unit);

  /// The text of [unit] once [factory] fixed its first diagnostic of a
  /// lint, or the text unchanged when the fix writes nothing.
  ///
  /// The fix runs as the fix command runs it, or as the editor does when
  /// [isBulk] is `false`.
  Future<String> fix(FixFactory factory, {bool isBulk = true}) async {
    final producer = await this.producer(factory, isBulk: isBulk);
    final builder = ChangeBuilder(session: unit.session);
    await producer.compute(builder);
    final edits = <SourceEdit>[
      for (final fileEdit in builder.sourceChange.edits)
        if (fileEdit.file == unit.path) ...fileEdit.edits,
    ];
    return SourceEdit.applySequence(unit.content, edits);
  }

  /// The edits [factory] makes for the first diagnostic of a lint of
  /// [unit], in every file it changes: the path of each file, and its
  /// text once fixed.
  Future<Map<String, String>> fixFiles(FixFactory factory) async {
    final producer = await this.producer(factory);
    final builder = ChangeBuilder(session: unit.session);
    await producer.compute(builder);
    final provider = unit.session.resourceProvider;
    return <String, String>{
      for (final fileEdit in builder.sourceChange.edits)
        fileEdit.file: SourceEdit.applySequence(provider.getFile(fileEdit.file).readAsStringSync(), fileEdit.edits),
    };
  }

  /// The fix [factory] makes for the first diagnostic of a lint of [unit],
  /// as the fix command runs it, or as the editor does when [isBulk] is `false`.
  Future<CorrectionProducer> producer(FixFactory factory, {bool isBulk = true}) async {
    final library = await unit.session.getResolvedLibraryContaining(unit.path);
    final diagnostic = unit.diagnostics.firstWhere((diagnostic) => diagnostic.diagnosticCode.type.name == 'LINT');
    return factory(
      context: CorrectionProducerContext.createResolved(
        libraryResult: library as ResolvedLibraryResult,
        unitResult: unit,
        applyingBulkFixes: isBulk,
        selectionOffset: diagnostic.offset,
        selectionLength: diagnostic.length,
      ),
    );
  }
}
