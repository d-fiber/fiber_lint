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

/// One quick fix applied by the fix command: the rule [code] fixed in the
/// file [path].
final class AppliedFix {
  /// The name of the rule, such as `prefer_arrow_body`.
  final String code;

  /// The absolute path of the file.
  final String path;

  /// The fix of [code] in [path].
  const AppliedFix({required this.code, required this.path});
}

/// What the fix command changed in a package.
///
/// ```dart
/// final report = await fixer.fix();
/// print('${report.fixes.length} fixes in ${report.files.length} files.');
/// ```
final class FixReport {
  /// Every fix applied, in the order of the passes.
  final List<AppliedFix> fixes;

  /// Why `dart format` failed on the changed files, `null` when it
  /// formatted them or had nothing to format. The fixes are kept: only
  /// their layout is left as the quick fixes wrote it.
  final String? formatFailure;

  /// The report of [fixes], and of the [formatFailure] that followed them.
  const FixReport(this.fixes, {this.formatFailure});

  /// The files changed, each once, in the order of their first fix.
  List<String> get files => <String>{for (final fix in fixes) fix.path}.toList();

  /// The fixes applied in [path].
  List<AppliedFix> fixesIn(String path) => <AppliedFix>[
    for (final fix in fixes)
      if (fix.path == path) fix,
  ];
}
