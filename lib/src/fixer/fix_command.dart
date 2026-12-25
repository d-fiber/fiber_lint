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

import 'dart:io';

import 'package:fiber_lint/src/error/common_lints_exception.dart';
import 'package:fiber_lint/src/fixer/fix_report.dart';
import 'package:fiber_lint/src/fixer/lint_fixer.dart';
import 'package:fiber_lint/src/lint.dart';
import 'package:path/path.dart' as p;

/// Runs the fix command of a plugin in the current package and returns its
/// exit code: `0` once fixed, `1` when it failed.
///
/// [arguments] are the files and folders to fix, relative to the package;
/// none fixes the whole package. Each umbrella package has a `fix`
/// executable that calls it with its rules:
///
/// ```dart
/// Future<void> main(List<String> arguments) async {
///   exitCode = await runFixCommand(
///     arguments: arguments,
///     lints: <Lint>[...commonLints, ...appLints],
///   );
/// }
/// ```
Future<int> runFixCommand({required List<String> arguments, required List<Lint> lints}) async {
  if (arguments.contains('-h') || arguments.contains('--help')) {
    stdout.writeln(_usage);
    return 0;
  }
  final directory = Directory.current;
  final FixReport report;
  try {
    report = await LintFixer(directory: directory, lints: lints).fix(arguments);
  } on CommonLintsException catch (failure) {
    stderr.writeln(failure.message);
    return 1;
  }
  stdout.writeln(_summary(report: report, directory: directory));
  final formatFailure = report.formatFailure;
  if (formatFailure != null) stderr.writeln('The fixed files could not be formatted: $formatFailure');
  return 0;
}

const String _usage = '''
Applies the quick fixes of the Fiber lint rules.

Usage: fix [<file or folder> ...]

With no file or folder, the whole package is fixed.''';

String _summary({required FixReport report, required Directory directory}) {
  if (report.fixes.isEmpty) return 'Nothing to fix.';
  final lines = <String>[
    for (final path in report.files) '${p.relative(path, from: directory.path)}: ${_counts(report.fixesIn(path))}',
    '${report.fixes.length} ${report.fixes.length == 1 ? 'fix' : 'fixes'} in ${report.files.length} ${report.files.length == 1 ? 'file' : 'files'}.',
  ];
  return lines.join('\n');
}

String _counts(List<AppliedFix> fixes) {
  final codes = <String>{for (final fix in fixes) fix.code};
  return <String>[for (final code in codes) '$code (${fixes.where((fix) => fix.code == code).length})'].join(', ');
}
