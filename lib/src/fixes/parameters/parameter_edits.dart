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
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fiber_lint/src/base/fix/text_edit.dart';

/// The edits of one file when a quick fix changes how parameters are
/// passed: each parameter list that declares one of them is written again,
/// and each kind of fix adds what its calls need.
abstract class ParameterEdits extends RecursiveAstVisitor<void> {
  /// The text of the file.
  final String content;

  /// The edits found so far, in the order of the file.
  final List<TextEdit> edits = <TextEdit>[];

  /// The edits of a file of [content].
  ParameterEdits(this.content);

  /// Whether the fix rewrites [parameter].
  bool isMoved(FormalParameter parameter);

  /// The parameters of a list of [all], [moved] rewritten, without the
  /// parentheses.
  String listOf({required List<FormalParameter> all, required List<FormalParameter> moved});

  /// The source of [parameter].
  String textOf(FormalParameter parameter) => content.substring(parameter.offset, parameter.end);

  @override
  void visitFormalParameterList(FormalParameterList node) {
    final all = node.parameters;
    final moved = <FormalParameter>[
      for (final parameter in all)
        if (isMoved(parameter)) parameter,
    ];
    if (moved.isNotEmpty) {
      edits.add(
        Replacement.between(
          offset: node.leftParenthesis.end,
          end: node.rightParenthesis.offset,
          text: listOf(all: all, moved: moved),
        ),
      );
    }
    super.visitFormalParameterList(node);
  }
}
