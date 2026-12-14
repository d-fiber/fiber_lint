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

/// A blank line between two fields of a class, or two values of an enum,
/// with no comment between them.
///
/// ```dart
/// bool isSyncing;
///
/// bool syncOnMeteredNetwork;
/// ```
///
/// The blank line goes: fields written one after the other read as one
/// list, and a comment is what sets one apart.
final class BlankLineBetween {
  /// The first token of the lower declaration, where the blank line ends.
  final Token next;

  /// The token that ends the upper declaration, a `;` or a `,`.
  final Token previous;

  const BlankLineBetween._({required this.next, required this.previous});

  /// The blank line above [node], when the member right above it in its
  /// class, or the value above it in its enum, is of the same kind.
  static BlankLineBetween? above(AnnotatedNode node) {
    final above = _above(node);
    if (above == null || node.documentationComment != null) return null;
    final next = node.metadata.isEmpty ? node.firstTokenAfterCommentAndMetadata : node.metadata.first.beginToken;
    final previous = next.previous;
    final root = node.root;
    if (next.precedingComments != null || previous == null || root is! CompilationUnit) {
      return null;
    }
    final lines = root.lineInfo;
    final gap = lines.getLocation(next.offset).lineNumber - lines.getLocation(previous.end).lineNumber;
    return gap > 1 ? BlankLineBetween._(next: next, previous: previous) : null;
  }

  static AstNode? _above(AnnotatedNode node) {
    final parent = node.parent;
    if (node is EnumConstantDeclaration && parent is EnumBody) {
      final index = parent.constants.indexOf(node);
      return index > 0 ? parent.constants[index - 1] : null;
    }
    if (node is! FieldDeclaration) return null;
    final members = switch (parent) {
      ClassBody(:final members) => members,
      EnumBody(:final members) => members,
      _ => null,
    };
    if (members == null) return null;
    final index = members.indexOf(node);
    final above = index > 0 ? members[index - 1] : null;
    return above is FieldDeclaration ? above : null;
  }

  /// The offset where the blank line starts, after [previous].
  int get offset => previous.end;

  /// The offset where it ends, at [next].
  int get end => next.offset;

  /// The text between [previous] and [next] once the blank line is gone:
  /// a line break and the indent of [next] in [content].
  String replacement(String content) {
    final lineStart = content.lastIndexOf('\n', next.offset) + 1;
    return '\n${content.substring(lineStart, next.offset)}';
  }
}
