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

import 'dart:convert';
import 'dart:io';

import 'package:fiber_lint/src/error/common_lints_error_code.dart';
import 'package:fiber_lint/src/error/common_lints_exception.dart';
import 'package:fiber_lint/src/fixer/reported_diagnostic.dart';

/// The diagnostics `dart analyze` reports in a package, the rules of the
/// analyzer plugins included.
///
/// It runs the `dart` that runs this program, so the fix uses the SDK of the
/// project.
final class AnalysisRun {
  /// The package analyzed.
  final Directory directory;

  /// A run in [directory], the root of a package.
  const AnalysisRun(this.directory);

  /// Every diagnostic of the package.
  Future<List<ReportedDiagnostic>> diagnostics() async {
    final ProcessResult result;
    try {
      result = await Process.run(Platform.resolvedExecutable, <String>[
        'analyze',
        '--format=json',
        '--no-fatal-warnings',
      ], workingDirectory: directory.path);
    } on ProcessException catch (error) {
      throw CommonLintsException(
        code: CommonLintsErrorCode.analysisFailed,
        message: 'dart analyze could not start in ${directory.path}.',
        cause: error,
      );
    }
    final json = reportOf(result.stdout as String);
    if (json == null) {
      throw CommonLintsException(
        code: CommonLintsErrorCode.analysisFailed,
        message:
            'dart analyze gave no report in ${directory.path}: '
            '${(result.stderr as String).trim()}',
      );
    }
    final Object? report;
    try {
      report = jsonDecode(json);
    } on FormatException catch (error) {
      throw CommonLintsException(
        code: CommonLintsErrorCode.analysisFailed,
        message: 'The report of dart analyze could not be read.',
        cause: error,
      );
    }
    if (report case {'diagnostics': final List<Object?> entries}) {
      return <ReportedDiagnostic>[for (final entry in entries) ?ReportedDiagnostic.fromJson(entry)];
    }
    return const <ReportedDiagnostic>[];
  }

  /// The JSON report in [output], what `dart analyze --format=json` prints:
  /// from its line that starts with `{"version"`, or else its first line
  /// that starts with `{`, so that a warning printed before the report,
  /// even one holding a brace, is skipped. `null` when there is none.
  static String? reportOf(String output) {
    final version = RegExp(r'^\{"version"', multiLine: true).firstMatch(output);
    final start = version?.start ?? RegExp(r'^\{', multiLine: true).firstMatch(output)?.start;
    return start == null ? null : output.substring(start);
  }
}
