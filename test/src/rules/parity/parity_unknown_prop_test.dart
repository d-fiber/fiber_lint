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

import 'package:fiber_lint/src/fixes/parity/write_parity_props.dart';
import 'package:fiber_lint/src/rules/parity/parity_unknown_prop.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/parity_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ParityUnknownPropTest);
  });
}

@reflectiveTest
final class ParityUnknownPropTest extends ParityRuleTest {
  @override
  void setUp() {
    rule = ParityUnknownProp();
    super.setUp();
  }

  String _task(String props) => code('''
final class Task with Parity {
  final String id;
  final List<String> tags;
  @ParityIgnore()
  final int reads;

  const Task({required this.id, required this.tags, this.reads = 0});

  int get count => tags.length;

  @override
  void props(ParityProps props) => props
$props;
}
''');

  Future<void> test_fieldsOnce() async {
    // Arrange
    final source = _task("    ..value(name: 'id', value: id)\n    ..value(name: 'tags', value: tags)");

    // Assert
    await assertNoDiagnostics(source);
  }

  Future<void> test_getter() async {
    // Arrange
    final source = _task(
      "    ..value(name: 'id', value: id)\n    ..value(name: 'tags', value: tags)\n    ..value(name: 'count', value: count)",
    );

    // Assert
    await assertDiagnostics(source, [
      lint(
        source.indexOf("..value(name: 'count'"),
        "..value(name: 'count', value: count)".length,
        messageContainsAll: <String>['is not a field of Task'],
      ),
    ]);
  }

  Future<void> test_computation() async {
    // Arrange
    final source = _task(
      "    ..value(name: 'id', value: id)\n    ..value(name: 'tags', value: tags)\n    ..value(name: 'size', value: tags.length)",
    );

    // Assert
    await assertDiagnostics(source, [
      lint(source.indexOf("..value(name: 'size'"), "..value(name: 'size', value: tags.length)".length),
    ]);
  }

  Future<void> test_repeatedField() async {
    // Arrange
    final source = _task(
      "    ..value(name: 'id', value: id)\n    ..value(name: 'tags', value: tags)\n    ..value(name: 'id', value: id)",
    );

    // Assert
    await assertDiagnostics(source, [
      lint(
        source.lastIndexOf("..value(name: 'id'"),
        "..value(name: 'id', value: id)".length,
        messageContainsAll: <String>['a second time'],
      ),
    ]);
  }

  Future<void> test_otherName() async {
    // Arrange
    final source = _task("    ..value(name: 'key', value: id)\n    ..value(name: 'tags', value: tags)");
    await assertDiagnostics(source, [
      lint(
        source.indexOf("..value(name: 'key'"),
        "..value(name: 'key', value: id)".length,
        messageContainsAll: <String>['under another name'],
      ),
    ]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParityProps.new);

    // Assert
    expect(fixed, _task("    ..value(name: 'id', value: id)\n    ..value(name: 'tags', value: tags)"));
  }

  Future<void> test_ignoredField() async {
    // Arrange
    final source = _task(
      "    ..value(name: 'id', value: id)\n    ..value(name: 'tags', value: tags)\n    ..value(name: 'reads', value: reads)",
    );
    await assertDiagnostics(source, [
      lint(
        source.indexOf("..value(name: 'reads'"),
        "..value(name: 'reads', value: reads)".length,
        messageContainsAll: <String>['@ParityIgnore()'],
      ),
    ]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParityProps.new);

    // Assert
    expect(fixed, _task("    ..value(name: 'id', value: id)\n    ..value(name: 'tags', value: tags)"));
  }

  Future<void> test_fixKeepsTheOrder() async {
    // Arrange
    final source = _task(
      "    ..value(name: 'tags', value: tags)\n    ..value(name: 'count', value: count)\n    ..value(name: 'id', value: id)",
    );
    await assertDiagnostics(source, [
      lint(source.indexOf("..value(name: 'count'"), "..value(name: 'count', value: count)".length),
    ]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParityProps.new);

    // Assert
    expect(fixed, _task("    ..value(name: 'tags', value: tags)\n    ..value(name: 'id', value: id)"));
  }
}
