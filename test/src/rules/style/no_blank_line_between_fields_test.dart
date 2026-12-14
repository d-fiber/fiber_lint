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

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:fiber_lint/src/fixes/style/remove_blank_line.dart';
import 'package:fiber_lint/src/rules/style/no_blank_line_between_fields.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoBlankLineBetweenFieldsTest);
  });
}

@reflectiveTest
final class NoBlankLineBetweenFieldsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoBlankLineBetweenFields();
    super.setUp();
  }

  Future<void> test_valuesOfAnEnum() async {
    // Arrange
    const code = '''
enum Event {
  sync('sync'),

  offline('sync_offline'),


  running('sync_running');

  final String id;

  const Event(this.id);
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('offline'), 7), lint(code.indexOf('running'), 7)]);
  }

  Future<void> test_fieldsOfAClass() async {
    // Arrange
    const code = '''
final class SettingsState {
  DateTime? _lastSyncedAt;

  bool _isSyncing;
  bool syncOnMeteredNetwork;

  @Deprecated('old')
  int count = 0;

  static const int most = 3;

  SettingsState(this._lastSyncedAt, {required bool isSyncing})
    : _isSyncing = isSyncing,
      syncOnMeteredNetwork = false;

  int read() => most + count + (_isSyncing ? 1 : 0) + (_lastSyncedAt == null ? 0 : 1);
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('bool _isSyncing'), 4),
      lint(code.indexOf('@Deprecated'), 1),
      lint(code.indexOf('static const'), 6),
    ]);
  }

  Future<void> test_onlyACommentSetsAFieldApart() async {
    // Arrange
    const code = '''
enum Event {
  sync,

  // Only on a metered network.
  metered,

  /// When a sync already runs.
  running
}

mixin Counted {
  int count = 0;

  /// The most it counts.
  int most = 3;

  int least = 0; // Never below.

  int step = 1;
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('int least'), 3)]);
  }

  Future<void> test_fieldAfterAMethod() async {
    // Arrange
    const code = '''
final class Counter {
  int count = 0;

  int read() => count;

  int most = 3;
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_fix() async {
    // Arrange
    const code = '''
final class State {
  int a = 0;

  int b = 1;
}
''';
    await assertDiagnostics(code, [lint(code.indexOf('int b'), 3)]);

    // Act
    final fixed = await FixRunner(result).fix(RemoveBlankLine.new);

    // Assert
    expect(fixed, '''
final class State {
  int a = 0;
  int b = 1;
}
''');
  }
}
