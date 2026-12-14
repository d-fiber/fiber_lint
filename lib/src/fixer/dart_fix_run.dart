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

import 'package:fiber_lint/src/error/common_lints_error_code.dart';
import 'package:fiber_lint/src/error/common_lints_exception.dart';
import 'package:fiber_lint/src/fixer/fix_report.dart';
import 'package:path/path.dart' as p;

/// The fixes of the Dart SDK that the fix command applies next to those of
/// the Fiber rules: every `const` the code can take is added, and every
/// `const` that a constant context already implies is removed.
///
/// `dart fix` applies them, since an analyzer plugin cannot reach the fixes
/// of the SDK. It only fixes what the analysis of the package reports, so a
/// rule that a project turns off stays off.
final class DartFixRun {
  /// The Dart lints whose fixes are applied.
  static const List<String> codes = <String>[
    'prefer_const_constructors',
    'prefer_const_constructors_in_immutables',
    'prefer_const_declarations',
    'prefer_const_literals_to_create_immutables',
    'unnecessary_const',
  ];
  static final RegExp _fixLine = RegExp(r'^\s+(\w+) [-•] (\d+) fix(?:es)?$');

  /// The package fixed.
  final Directory directory;

  /// A run in [directory], the root of a package.
  const DartFixRun(this.directory);

  /// Applies the fixes of [codes] to [target], the absolute path of a file or
  /// a folder of the package, and returns them.
  Future<List<AppliedFix>> apply(String target) async {
    final ProcessResult result;
    try {
      result = await Process.run(Platform.resolvedExecutable, <String>[
        'fix',
        '--apply',
        '--code=${codes.join(',')}',
        target,
      ], workingDirectory: directory.path);
    } on ProcessException catch (error) {
      throw CommonLintsException(
        code: CommonLintsErrorCode.dartFixFailed,
        message: 'dart fix could not start in ${directory.path}.',
        cause: error,
      );
    }
    if (result.exitCode != 0) {
      throw CommonLintsException(
        code: CommonLintsErrorCode.dartFixFailed,
        message:
            'dart fix failed on $target: '
            '${'${result.stderr}${result.stdout}'.trim()}',
      );
    }
    final root = FileSystemEntity.isDirectorySync(target) ? target : p.dirname(target);
    return appliedFixes(output: result.stdout as String, root: root);
  }

  /// The fixes listed in [output], what `dart fix --apply` prints, whose
  /// files are relative to [root].
  ///
  /// `dart fix` names each file it changed, then one line per code with the
  /// number of its fixes:
  ///
  /// ```text
  /// tasks_view.dart
  ///   prefer_const_constructors - 2 fixes
  /// ```
  static List<AppliedFix> appliedFixes({required String output, required String root}) {
    final fixes = <AppliedFix>[];
    String? file;
    for (final line in output.split('\n')) {
      final text = line.trimRight();
      final match = _fixLine.firstMatch(text);
      if (match != null && file != null) {
        final path = p.normalize(p.join(root, file));
        final count = int.parse(match.group(2)!);
        fixes.addAll(<AppliedFix>[for (var fix = 0; fix < count; fix++) AppliedFix(code: match.group(1)!, path: path)]);
      } else if (text.endsWith('.dart') && !text.startsWith(' ')) {
        file = text;
      }
    }
    return fixes;
  }
}
