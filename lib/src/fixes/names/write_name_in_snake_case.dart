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

import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/src/analysis/names/text_name.dart';
import 'package:fiber_lint/src/base/fix/quick_fix.dart';
import 'package:fiber_lint/src/base/fix/text_edit.dart';

/// The quick fix of the rules on a name written as text, such as the tag
/// of a `@Log` group or the name of a `@Service`: writes it in snake_case,
/// which gives the same Dart member.
///
/// ```dart
/// @Log(tag: 'taskList')  // before
/// @Log(tag: 'task_list') // after: still log.taskList
/// ```
///
/// A text whose snake_case form the build would still refuse, such as one
/// that starts with a digit, is left for the developer to rename.
final class WriteNameInSnakeCase extends AutomaticFix with FileEdits {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.writeNameInSnakeCase',
    DartFixKindPriority.standard,
    'Write the name in snake_case',
  );

  /// The fix for the diagnostic of [context].
  WriteNameInSnakeCase({required super.context}) : super(fixKind: kind);

  @override
  List<TextEdit> get edits {
    final literal = node;
    if (literal is! SimpleStringLiteral) return const <TextEdit>[];
    final fixed = TextName(TextName(literal.value).snakeCase);
    if (!fixed.isValid || fixed.text == literal.value) return const <TextEdit>[];
    return <TextEdit>[Replacement(range: SourceRange(literal.offset, literal.length), text: "'${fixed.text}'")];
  }
}
