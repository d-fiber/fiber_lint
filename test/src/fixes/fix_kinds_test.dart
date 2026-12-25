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
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_lint/src/fixes/comments/remove_fiber_ignore.dart';
import 'package:fiber_lint/src/fixes/parameters/rename_to_wildcard.dart';
import 'package:fiber_lint/src/fixes/parameters/write_parameter_positional.dart';
import 'package:fiber_lint/src/fixes/parity/write_parity_props.dart';
import 'package:fiber_lint/src/fixes/style/add_extension_suffix.dart';
import 'package:fiber_lint/src/fixes/style/convert_to_arrow_body.dart';
import 'package:fiber_lint/src/fixes/style/move_fields_first.dart';
import 'package:fiber_lint/src/fixes/style/remove_blank_line.dart';
import 'package:fiber_lint/src/fixes/style/rename_boolean.dart';
import 'package:fiber_lint/src/fixes/style/write_guard_on_one_line.dart';
import 'package:fiber_lint/src/fixes/style/write_map.dart';
import 'package:fiber_lint/src/rules/style/prefer_arrow_body.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(FixKindsTest);
  });
}

@reflectiveTest
final class FixKindsTest extends AnalysisRuleTest {
  static const List<FixFactory> _factories = <FixFactory>[
    AddExtensionSuffix.new,
    ConvertToArrowBody.new,
    MoveFieldsFirst.new,
    RemoveBlankLine.new,
    RemoveFiberIgnore.new,
    RenameBoolean.new,
    RenameToWildcard.new,
    WriteGuardOnOneLine.new,
    WriteMap.new,
    WriteParameterPositional.new,
    WriteParityProps.new,
  ];

  @override
  void setUp() {
    rule = PreferArrowBody();
    super.setUp();
  }

  Future<void> test_everyFixHasAFiberKind() async {
    // Arrange
    const code = '''
int twice(int value) {
  return value * 2;
}
''';
    await assertDiagnostics(code, [lint(code.indexOf('{'), code.length - 1 - code.indexOf('{'))]);
    final runner = FixRunner(result);

    // Act
    final producers = <CorrectionProducer>[for (final factory in _factories) await runner.producer(factory)];

    // Assert
    for (final producer in producers) {
      expect(producer.fixKind?.id, startsWith('fiber.fix.'));
      expect(producer.multiFixKind, anyOf(isNull, producer.fixKind));
      expect(producer.canBeAppliedAutomatically, producer.canBeAppliedAcrossSingleFile);
      expect(producer.fixArguments, anyOf(isNull, isA<List<String>>()));
    }
  }
}
