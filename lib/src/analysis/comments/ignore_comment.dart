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

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';

/// An `// ignore:` or `// ignore_for_file:` comment, with the codes it
/// silences, read the way the analyzer reads them.
///
/// ```dart
/// // ignore: my_lints/use_format, unused_local_variable
/// ```
///
/// holds two codes: `my_lints/use_format`, whose plugin is
/// `my_lints`, and `unused_local_variable`. The text after the last
/// code, as in `// ignore: unused_element, kept for the tests`, is not a
/// code.
final class IgnoreComment {
  /// A line ignore: `//`, more slashes allowed, spaces, then `ignore:`.
  static final RegExp _ignore = RegExp('^//+ *ignore:');

  /// A file ignore: two slashes, spaces, then `ignore_for_file:`.
  static final RegExp _ignoreForFile = RegExp('^// *ignore_for_file:');

  /// One code: `name`, `plugin/name` or `type=kind`, followed by a space,
  /// a comma or the end of the comment.
  static final RegExp _code = RegExp(
    r'(?:(type)[ \t\r\n]*=[ \t\r\n]*([A-Za-z_]\w*)|'
    r'([A-Za-z_]\w*)(?:/([A-Za-z_]\w*))?)(?=[ \t,]|$)',
    caseSensitive: false,
  );

  /// The spaces between two codes.
  static final RegExp _spaces = RegExp(r'[ \t\r\n]*');

  /// The comment.
  final Token token;

  /// The codes it silences, in the order they are written.
  final List<IgnoredCode> codes;

  /// The [codes] of [token].
  const IgnoreComment({required this.token, required this.codes});

  /// The ignore comment [comment] is, or `null` when it is another
  /// comment or silences nothing.
  static IgnoreComment? of(Token comment) {
    final lexeme = comment.lexeme;
    if (!_ignore.hasMatch(lexeme) && !_ignoreForFile.hasMatch(lexeme)) {
      return null;
    }
    final codes = <IgnoredCode>[];
    var position = lexeme.indexOf(':') + 1;
    while (true) {
      position = _spaces.matchAsPrefix(lexeme, position)!.end;
      final match = _code.matchAsPrefix(lexeme, position);
      if (match == null) break;
      final isType = match[1] != null;
      final isPluginNamed = match[4] != null;
      codes.add(
        IgnoredCode(
          offset: comment.offset + match.start,
          text: match[0]!,
          plugin: isPluginNamed ? match[3] : null,
          name: isType ? match[2]! : match[isPluginNamed ? 4 : 3]!,
          isType: isType,
        ),
      );
      position = _spaces.matchAsPrefix(lexeme, match.end)!.end;
      if (position == lexeme.length || lexeme[position] != ',') break;
      position++;
    }
    if (codes.isEmpty) return null;
    return IgnoreComment(token: comment, codes: codes);
  }

  /// The ignore comments of [unit], those before its end of file included.
  static List<IgnoreComment> allIn(CompilationUnit unit) {
    final comments = <IgnoreComment>[];
    Token? token = unit.beginToken;
    while (token != null) {
      for (Token? next = token.precedingComments; next != null;) {
        final comment = of(next);
        if (comment != null) comments.add(comment);
        next = next.next;
      }
      if (token.isEof) break;
      token = token.next;
    }
    return comments;
  }
}

/// One code of an [IgnoreComment]: what the analyzer stops reporting.
///
/// In `// ignore: my_lints/use_format, type=lint`, the first code
/// has the [plugin] `my_lints` and the [name] `use_format`; the
/// second one [isType], with the [name] `lint`.
final class IgnoredCode {
  /// Where the code starts in the file.
  final int offset;

  /// The code as written, as `my_lints/use_format` or `type=lint`.
  final String text;

  /// The plugin before the slash, or `null` for a code of Dart itself or a
  /// type.
  final String? plugin;

  /// The name of the diagnostic, or the kind of the type.
  final String name;

  /// Whether the code silences a whole type of diagnostics, as `type=lint`.
  final bool isType;

  /// The code [text] at [offset].
  const IgnoredCode({
    required this.offset,
    required this.text,
    required this.plugin,
    required this.name,
    required this.isType,
  });

  /// Where the code ends in the file.
  int get end => offset + text.length;
}
