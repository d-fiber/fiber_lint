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
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/src/base/fix/text_edit.dart';

/// A quick fix of a rule, by how far the editor and the fix command may
/// apply it: everywhere at once, at one diagnostic only, or with edits in
/// other files.
///
/// The kind is given once, to the constructor, and serves as the kind of
/// the fix and, for a fix applied everywhere, of the fix of the whole file:
///
/// ```dart
/// final class RemoveBlankLine extends AutomaticFix {
///   static const kind = FixKind('fiber.fix.removeBlankLine', DartFixKindPriority.standard, 'Remove the blank line');
///
///   RemoveBlankLine({required super.context}) : super(fixKind: kind);
///
///   @override
///   Future<void> compute(ChangeBuilder builder) async { ... }
/// }
/// ```
sealed class QuickFix extends ResolvedCorrectionProducer {
  @override
  final FixKind fixKind;

  /// The fix of kind [fixKind] for the diagnostic of [context].
  QuickFix({required super.context, required this.fixKind});

  /// Writes [edits] in the file of the diagnostic.
  Future<void> writeEdits({required ChangeBuilder builder, required List<TextEdit> edits}) =>
      builder.addDartFileEdit(file, (builder) {
        for (final edit in edits) {
          edit.writeTo(builder);
        }
      });
}

/// A fix safe to apply to every diagnostic at once, as the fix command and
/// the fix of the whole file do.
abstract class AutomaticFix extends QuickFix {
  /// The fix of kind [fixKind] for the diagnostic of [context].
  AutomaticFix({required super.context, required super.fixKind});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get multiFixKind => fixKind;
}

/// A fix that asks for a choice of the developer, so it is applied to one
/// diagnostic at a time, never in bulk.
abstract class SingleLocationFix extends QuickFix {
  /// The fix of kind [fixKind] for the diagnostic of [context].
  SingleLocationFix({required super.context, required super.fixKind});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;
}

/// A fix whose edits reach other files than the one of its diagnostic.
abstract class AcrossFilesFix extends QuickFix {
  /// The fix of kind [fixKind] for the diagnostic of [context].
  AcrossFilesFix({required super.context, required super.fixKind});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.acrossFiles;
}

/// A quick fix that only changes the file of its diagnostic: it says what
/// it changes, and nothing when it does not apply.
///
/// ```dart
/// final class RenameToWildcard extends AutomaticFix with FileEdits {
///   RenameToWildcard({required super.context}) : super(fixKind: kind);
///
///   @override
///   List<TextEdit> get edits {
///     final name = node.thisOrAncestorOfType<FormalParameter>()?.name;
///     if (name == null) return const <TextEdit>[];
///     return <TextEdit>[Replacement(range: SourceRange(name.offset, name.length), text: '_')];
///   }
/// }
/// ```
mixin FileEdits on QuickFix {
  /// The edits of the file of the diagnostic, none when the fix does not
  /// apply there.
  List<TextEdit> get edits;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final edits = this.edits;
    if (edits.isEmpty) return;
    await writeEdits(builder: builder, edits: edits);
  }
}
