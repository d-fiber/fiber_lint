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

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analyzer/dart/analysis/results.dart';

/// A quick fix that also edits the other files of the package, such as
/// the calls of a function whose parameters it rewrites: it reads the
/// files that may need an edit, resolved.
///
/// ```dart
/// final units = await resolvedFilesWhere((content) => content.contains(name));
/// ```
mixin PackageFiles on ResolvedCorrectionProducer {
  /// The file of the diagnostic, then each other Dart file of the package
  /// whose text passes [mayNeedEdit], resolved. A file that cannot be read
  /// is left out.
  Future<List<ResolvedUnitResult>> resolvedFilesWhere(bool Function(String content) mayNeedEdit) async {
    final units = <ResolvedUnitResult>[unitResult];
    final session = unitResult.session;
    final provider = session.resourceProvider;
    for (final path in session.analysisContext.contextRoot.analyzedFiles()) {
      if (!path.endsWith('.dart') || path == unitResult.path) continue;
      final String content;
      try {
        content = provider.getFile(path).readAsStringSync();
      } on Exception {
        continue;
      }
      if (!mayNeedEdit(content)) continue;
      final unit = await session.getResolvedUnit(path);
      if (unit is ResolvedUnitResult) {
        units.add(unit);
      }
    }
    return units;
  }
}
