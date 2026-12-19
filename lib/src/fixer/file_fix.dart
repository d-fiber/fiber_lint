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

  /// The absolute path of the file.
  final String path;

  /// The changes to the text of the file.
  final List<SourceEdit> edits;

  /// The [edits] to [path] that fix the diagnostic [code].
  const FileFix({required this.code, required this.path, required this.edits});

  /// Where the first edit starts.
  int get start => edits.map((edit) => edit.offset).reduce(min);

  /// Whether the edits change [content]: a fix that writes the code back
  /// as it is changes nothing, and is not applied, so that the passes of
  /// the fix command stop.
  bool changes(String content) => apply(content: content, fixes: <FileFix>[this]) != content;

  /// Whether one of the edits touches one of those of [other], in the same
  /// file: both cannot be applied to the same text. Two insertions at the
  /// same place touch, as their order would be a guess, unless both insert
  /// indented members, such as two methods written at the end of the same
  /// extension: those go in one after the other, in the order of the fixes.
  /// Two insertions at the top level, such as two new classes that each
  /// declare the same thing, still touch, and so do two members of the same
  /// name, such as two fixes that each write a helper `keepState`: the
  /// second one waits for the next pass, which sees the first one and picks
  /// another name.
  bool touches(FileFix other) =>
      path == other.path &&
      edits.any(
        (edit) => other.edits.any(
          (otherEdit) => edit.offset == otherEdit.offset
              ? !(_isMemberInsertion(edit) &&
                    _isMemberInsertion(otherEdit) &&
                    _memberNameOf(edit) != _memberNameOf(otherEdit))
              : edit.offset < otherEdit.offset + otherEdit.length && otherEdit.offset < edit.offset + edit.length,
        ),
      );

  /// Whether [edit] inserts text whose first line is indented, a member of
  /// a class or an extension, and changes nothing else.
  /// The name of the member [edit] inserts: the last word before its
  /// first `(`, `=` or `;`, its type parameters left out, `keepState` for
  /// `Future<void> keepState(int value) async => ...`, `total` for
  /// `int get total => 0;`.
  static String? _memberNameOf(SourceEdit edit) {
    final declaration = edit.replacement.trimLeft().split(RegExp('[(=;{]')).first;
    return RegExp(r'(\w+)\s*(<[^()]*>)?\s*$').firstMatch(declaration)?.group(1);
  }

  static bool _isMemberInsertion(SourceEdit edit) =>
      edit.length == 0 && RegExp(r'^\n*[ \t]+\S').hasMatch(edit.replacement);

  /// [content] with the edits of [fixes], which do not overlap.
  static String apply({required String content, required List<FileFix> fixes}) {
    final ordered = <SourceEdit>[for (final fix in fixes) ...fix.edits];
    final indexes = List<int>.generate(ordered.length, (index) => index)
      ..sort((first, second) {
        final byOffset = ordered[second].offset.compareTo(ordered[first].offset);
        return byOffset != 0 ? byOffset : second.compareTo(first);
      });
    final edits = indexes.map((index) => ordered[index]);
    var text = content;
    for (final edit in edits) {
      text = text.replaceRange(edit.offset, edit.offset + edit.length, edit.replacement);
    }
    return text;
  }
}
