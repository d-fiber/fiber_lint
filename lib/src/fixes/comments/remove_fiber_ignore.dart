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
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/src/analysis/comments/ignore_comment.dart';

/// The quick fix of `no_fiber_ignore`: removes the code from the ignore
/// comment, and the comment with it when nothing else is left in it.
///
/// Before, then after:
///
/// ```dart
/// // ignore: fiber_lints/prefer_arrow_body, unused_local_variable
///
/// // ignore: unused_local_variable
/// ```
///
/// A comment on a line of its own goes with its line; one at the end of a
/// line of code goes with the spaces before it.
final class RemoveFiberIgnore extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.removeFiberIgnore',
    DartFixKindPriority.standard,
    'Remove the ignore of the Fiber rule',
  );

  /// The fix for the diagnostic of [context].
  RemoveFiberIgnore({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final offset = diagnosticOffset ?? selectionOffset;
    for (final comment in IgnoreComment.allIn(unit)) {
      final codes = comment.codes;
      final index = codes.indexWhere((code) => code.offset == offset);
      if (index == -1) continue;
      final range = _rangeOf(comment: comment, index: index);
      await builder.addDartFileEdit(file, (builder) {
        builder.addDeletion(range);
      });
      return;
    }
  }

  /// What to delete for the code at [index] of [comment]: the code with
  /// the comma and the spaces that part it from the next one, or from the
  /// one before when it is the last, or the whole comment when it is alone.
  SourceRange _rangeOf({required IgnoreComment comment, required int index}) {
    final codes = comment.codes;
    if (codes.length == 1) return _commentRange(comment);
    final code = codes[index];
    if (index < codes.length - 1) {
      return SourceRange(code.offset, codes[index + 1].offset - code.offset);
    }
    final previous = codes[index - 1];
    return SourceRange(previous.end, code.end - previous.end);
  }

  /// The lines of [comment] when it stands alone on them, else the comment
  /// with the spaces before it.
  SourceRange _commentRange(IgnoreComment comment) {
    final content = unitResult.content;
    final start = comment.token.offset;
    final end = comment.token.end;
    final lineStart = start == 0 ? 0 : content.lastIndexOf('\n', start - 1) + 1;
    final newline = content.indexOf('\n', end);
    final lineEnd = newline == -1 ? content.length : newline + 1;
    final before = content.substring(lineStart, start);
    if (before.trim().isEmpty) {
      return SourceRange(lineStart, lineEnd - lineStart);
    }
    final spaces = before.length - before.trimRight().length;
    return SourceRange(start - spaces, end - start + spaces);
  }
}
