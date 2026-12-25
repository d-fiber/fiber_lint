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

import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_dart.dart';

/// One change a quick fix makes to the text of a file: text put in, taken
/// out or written over.
///
/// A fix describes what it changes as a list of these, and the change
/// builder writes them, whatever their kind:
///
/// ```dart
/// final edits = <TextEdit>[
///   Insertion(offset: order.offset, text: order.text),
///   for (final range in order.removals) Deletion(range),
/// ];
/// ```
sealed class TextEdit {
  /// An edit of the text of a file.
  const TextEdit();

  /// Writes this edit with [builder].
  void writeTo(DartFileEditBuilder builder);
}

/// Text put in at [offset], the text around it kept.
final class Insertion extends TextEdit {
  /// Where [text] goes.
  final int offset;

  /// What is put in.
  final String text;

  /// [text], put in at [offset].
  const Insertion({required this.offset, required this.text});

  @override
  void writeTo(DartFileEditBuilder builder) => builder.addSimpleInsertion(offset, text);
}

/// The text of [range], taken out.
final class Deletion extends TextEdit {
  /// What is taken out.
  final SourceRange range;

  /// The text of [range], taken out.
  const Deletion(this.range);

  @override
  void writeTo(DartFileEditBuilder builder) => builder.addDeletion(range);
}

/// The text of [range], written over with [text].
final class Replacement extends TextEdit {
  /// What is written over.
  final SourceRange range;

  /// What is written in its place.
  final String text;

  /// The text of [range], written over with [text].
  const Replacement({required this.range, required this.text});

  /// The text from [offset] to [end], written over with [text].
  Replacement.between({required int offset, required int end, required this.text})
    : range = SourceRange(offset, end - offset);

  @override
  void writeTo(DartFileEditBuilder builder) => builder.addSimpleReplacement(range, text);
}
