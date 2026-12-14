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
import 'package:analyzer/source/source_range.dart';

/// The order of the members of a class: its fields first, then its
/// constructors and its methods.
///
/// Gives the fields written below a constructor or a method, and the edit
/// that moves them above, in the order they were written:
///
/// ```dart
/// final order = FieldOrder.of(members: body.members, content: content);
/// ```
final class FieldOrder {
  /// The fields written below a constructor or a method.
  final List<FieldDeclaration> misplaced;

  /// The text of [misplaced] to remove, each with its comments and the
  /// blank line after it.
  final List<SourceRange> removals;

  /// Where [text] goes: the start of the line of the first constructor or
  /// method.
  final int offset;

  /// The fields of [misplaced] as they were written, a group of fields
  /// written together staying together, followed by a blank line.
  final String text;

  FieldOrder._({required this.misplaced, required this.removals, required this.offset, required this.text});

  /// The members of a class body, enum body or extension body, or an empty
  /// list for another node.
  static List<ClassMember> membersOf(AstNode? body) => switch (body) {
    ClassBody() => body.members,
    EnumBody() => body.members,
    _ => const <ClassMember>[],
  };

  /// The move of the misplaced fields of [members], or `null` when the
  /// fields already come first. [content] is the text of the file.
  static FieldOrder? of({required List<ClassMember> members, required String content}) {
    final first = members.indexWhere((member) => member is! FieldDeclaration);
    if (first < 0) return null;
    final misplaced = <FieldDeclaration>[
      for (final member in members.skip(first))
        if (member is FieldDeclaration) member,
    ];
    if (misplaced.isEmpty) return null;
    final removals = <SourceRange>[];
    final text = StringBuffer();
    FieldDeclaration? previous;
    for (final field in misplaced) {
      final start = _startOfLine(content: content, offset: _start(field));
      final end = _endOfLine(content: content, offset: field.end);
      if (previous != null) {
        text.write(_isRightAfter(field: field, previous: previous, content: content) ? '\n' : '\n\n');
      }
      text.write(content.substring(start, end).trimRight());
      removals.add(SourceRange(start, _afterBlank(content: content, offset: end) - start));
      previous = field;
    }
    text.write('\n\n');
    return FieldOrder._(
      misplaced: misplaced,
      removals: removals,
      offset: _startOfLine(content: content, offset: _start(members[first])),
      text: text.toString(),
    );
  }

  /// Whether [field] was written on the line right after [previous].
  static bool _isRightAfter({
    required FieldDeclaration field,
    required FieldDeclaration previous,
    required String content,
  }) => _nextLine(content: content, offset: previous.end) == _lineStart(content: content, offset: _start(field));

  /// The start of [member] with the comments written above it.
  static int _start(ClassMember member) {
    final comment = member.beginToken.precedingComments;
    return comment == null || comment.offset > member.offset ? member.offset : comment.offset;
  }

  /// The start of the line of [offset] when only spaces come before it on
  /// that line, or [offset] itself, as in `class A { A(); int x = 0; }`.
  static int _startOfLine({required String content, required int offset}) {
    final start = _lineStart(content: content, offset: offset);
    return content.substring(start, offset).trim().isEmpty ? start : offset;
  }

  /// The start of the next line when only spaces or a comment follow
  /// [offset] on its line, or the end of the spaces after [offset].
  static int _endOfLine({required String content, required int offset}) {
    final end = _nextLine(content: content, offset: offset);
    final rest = content.substring(offset, end).trim();
    if (rest.isEmpty || rest.startsWith('//')) return end;
    var after = offset;
    while (after < content.length && (content[after] == ' ' || content[after] == '\t')) {
      after++;
    }
    return after;
  }

  static int _lineStart({required String content, required int offset}) => content.lastIndexOf('\n', offset - 1) + 1;

  static int _nextLine({required String content, required int offset}) {
    final end = content.indexOf('\n', offset);
    return end < 0 ? content.length : end + 1;
  }

  static int _afterBlank({required String content, required int offset}) {
    final end = _nextLine(content: content, offset: offset);
    return content.substring(offset, end).trim().isEmpty && end > offset ? end : offset;
  }
}
