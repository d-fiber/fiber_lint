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

import 'package:fiber_lint/src/fixer/file_fix.dart';

/// The edits of one quick fix, in the file of its diagnostic and in the
/// other files it changes, kept together: they are applied all or none.
///
/// A fix that changes a declaration changes its calls with it, so that
/// the package still compiles between two passes of the fix command.
final class PackageFix {
  /// The edits of each file, the file of the diagnostic first.
  final List<FileFix> files;

  /// The fix made of [files], which holds one file at least.
  const PackageFix(this.files);

  /// The name of the rule fixed.
  String get code => files.first.code;

  /// The absolute path of the file of the diagnostic.
  String get path => files.first.path;

  /// Whether one of the edits touches one of those of [other].
  bool touches(PackageFix other) => files.any((file) => other.files.any(file.touches));

  /// The fixes of [fixes] that do not touch each other, the first ones in
  /// their file kept: a fix inside another one waits for the next pass,
  /// which sees the code the first one wrote.
  static List<PackageFix> separate(List<PackageFix> fixes) {
    final sorted = fixes.toList()
      ..sort((first, second) {
        final byPath = first.path.compareTo(second.path);
        return byPath != 0 ? byPath : first.files.first.start.compareTo(second.files.first.start);
      });
    final kept = <PackageFix>[];
    for (final fix in sorted) {
      if (!kept.any(fix.touches)) {
        kept.add(fix);
      }
    }
    return kept;
  }
}
