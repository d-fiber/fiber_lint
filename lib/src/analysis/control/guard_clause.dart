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

/// An `if` whose block only leaves: a `return`, a `continue` or a `break`,
/// that reads better on one line.
///
/// ```dart
/// if (disposed) {
///   return;
/// }
///
/// if (disposed) return;
/// ```
///
/// The `if` has no `else` and is not the `else if` of another `if`, since
/// `dart format` writes an unbraced branch of an `if` chain over two lines.
/// Its block holds that one statement and no comment, its condition and its
/// statement hold on one line each, and the line it gives stays within
/// [width] columns.
final class GuardClause {
  /// The longest line `dart format` keeps whole at the page width of 120.
  static const int width = 120;

  /// The `if` whose block is replaced.
  final IfStatement statement;

  /// The text of the statement of the block, such as `return;`.
  final String jump;

  const GuardClause._({required this.statement, required this.jump});

  /// The guard [statement] is, in [content], or `null` when it stays a
  /// block.
  static GuardClause? of({required IfStatement statement, required String content}) {
    final block = statement.thenStatement;
    final parent = statement.parent;
    if (statement.elseStatement != null ||
        (parent is IfStatement && identical(parent.elseStatement, statement)) ||
        block is! Block ||
        block.statements.length != 1 ||
        block.leftBracket.precedingComments != null) {
      return null;
    }
    final inner = block.statements.single;
    if (inner is! ReturnStatement && inner is! ContinueStatement && inner is! BreakStatement) {
      return null;
    }
    final jump = content.substring(inner.offset, inner.end);
    final inside = content.substring(block.leftBracket.end, block.rightBracket.offset).trim();
    final header = content.substring(statement.ifKeyword.offset, statement.rightParenthesis.end);
    if (inside != jump || header.contains('\n') || jump.contains('\n')) {
      return null;
    }
    final lineStart = content.lastIndexOf('\n', statement.offset) + 1;
    final column = statement.offset - lineStart;
    if (column + header.length + 1 + jump.length > width) return null;
    return GuardClause._(statement: statement, jump: jump);
  }

  /// The offset where the block starts, after the condition.
  int get offset => statement.rightParenthesis.end;

  /// The offset where the block ends.
  int get end => statement.thenStatement.end;

  /// The text that replaces the block: ` return;`.
  String get replacement => ' $jump';
}
