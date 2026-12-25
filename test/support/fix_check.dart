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

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:fiber_lint/src/lint.dart';

import 'fix_runner.dart';

/// A rule test that checks what the quick fix of the rule leaves behind: the
/// fixed code is written back and analyzed again, so a test reads the compile
/// errors the fix introduced.
abstract base class FixCheckTest extends AnalysisRuleTest {
  /// Resolves [code] as the test file and returns the diagnostics of the rule.
  Future<List<Diagnostic>> lintsOf(String code) async {
    newFile(testFilePath, code);
    result = await resolveFile(testFilePath);
    return <Diagnostic>[
      for (final diagnostic in result.diagnostics)
        if (diagnostic.diagnosticCode.lowerCaseName == rule.name) diagnostic,
    ];
  }

  /// The compile errors of the file at [path], as analyzed now.
  Future<List<String>> errorsIn(String path) async {
    final unit = await resolveFile(path);
    return errorsOf(unit);
  }

  /// The compile errors of [unit].
  List<String> errorsOf(ResolvedUnitResult unit) => <String>[
    for (final diagnostic in unit.diagnostics)
      if (diagnostic.severity == Severity.error) '${diagnostic.diagnosticCode.lowerCaseName}: ${diagnostic.message}',
  ];

  /// Resolves [code], applies [factory] to the first diagnostic of the rule in
  /// every file it edits, as the fix command does, and returns the text of
  /// the test file once fixed, or [code] when the rule reports nothing.
  Future<String> fixed({required String code, required FixFactory factory, bool isBulk = true}) async {
    final lints = await lintsOf(code);
    if (lints.isEmpty) return code;
    if (!isBulk) return FixRunner(result).fix(factory, isBulk: false);
    final files = await FixRunner(result).fixFiles(factory);
    for (final entry in files.entries) {
      newFile(entry.key, entry.value);
    }
    return files[testFilePath] ?? code;
  }

  /// The compile errors in [path] once [factory] fixed [code], [path] being
  /// the test file when left out.
  Future<List<String>> errorsAfterFix({required String code, required FixFactory factory, String? path}) async {
    final text = await fixed(code: code, factory: factory);
    newFile(testFilePath, text);
    return errorsIn(path ?? testFilePath);
  }
}
