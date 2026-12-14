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

import 'dart:math';

import 'package:analyzer_plugin/protocol/protocol_common.dart';

/// The edits of one quick fix in one file, kept together: they are applied
/// all or none.
final class FileFix {
  /// The name of the rule fixed.
  final String code;

  /// The changes to the text of the file.
  final List<SourceEdit> edits;

  /// The [edits] that fix the diagnostic [code].
  const FileFix({required this.code, required this.edits});

  /// Where the first edit starts.
  int get start => edits.map((edit) => edit.offset).reduce(min);

  /// Where the last edit ends.
  int get end => edits.map((edit) => edit.offset + edit.length).reduce(max);

  /// Whether the edits change [content]: a fix that writes the code back
  /// as it is changes nothing, and is not applied, so that the passes of
  /// the fix command stop.
  bool changes(String content) => apply(content: content, fixes: <FileFix>[this]) != content;

  /// The fixes of [fixes] that do not touch each other, the first ones
  /// kept: a fix inside another one waits for the next pass, which sees the
  /// code the first one wrote.
  static List<FileFix> separate(List<FileFix> fixes) {
    final sorted = fixes.toList()..sort((first, second) => first.start.compareTo(second.start));
    final kept = <FileFix>[];
    var end = -1;
    for (final fix in sorted) {
      if (fix.start >= end) {
        kept.add(fix);
        end = fix.end;
      }
    }
    return kept;
  }

  /// [content] with the edits of [fixes], which do not overlap.
  static String apply({required String content, required List<FileFix> fixes}) {
    final edits = <SourceEdit>[for (final fix in fixes) ...fix.edits]
      ..sort((first, second) => second.offset.compareTo(first.offset));
    var text = content;
    for (final edit in edits) {
      text = text.replaceRange(edit.offset, edit.offset + edit.length, edit.replacement);
    }
    return text;
  }
}
