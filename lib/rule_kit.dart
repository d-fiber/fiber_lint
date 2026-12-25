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

/// What the rules of a plugin are built on, next to `package:fiber_lint/fiber_lint.dart`:
/// `CodeRule` and its `RuleVisitor`; the quick fixes `AutomaticFix`,
/// `SingleLocationFix` and `AcrossFilesFix`, with their `TextEdit`s and the
/// `PackageFiles` they may edit; and the reading the plugins share: a
/// `LibraryCache`, the annotation names of an element, a `RawLogCall`, a
/// `TextName` and its quick fix `WriteNameInSnakeCase`.
///
/// ```dart
/// import 'package:fiber_lint/fiber_lint.dart';
/// import 'package:fiber_lint/rule_kit.dart';
///
/// final class NoTodo extends CodeRule { ... }
/// ```
library;

export 'package:fiber_lint/src/analysis/library/library_cache.dart';
export 'package:fiber_lint/src/analysis/logs/raw_log_call.dart';
export 'package:fiber_lint/src/analysis/members/annotation_names.dart';
export 'package:fiber_lint/src/analysis/names/text_name.dart';
export 'package:fiber_lint/src/base/fix/package_files.dart';
export 'package:fiber_lint/src/base/fix/quick_fix.dart';
export 'package:fiber_lint/src/base/fix/text_edit.dart';
export 'package:fiber_lint/src/base/rule/code_rule.dart';
export 'package:fiber_lint/src/base/rule/rule_visitor.dart';
export 'package:fiber_lint/src/fixes/names/write_name_in_snake_case.dart';
