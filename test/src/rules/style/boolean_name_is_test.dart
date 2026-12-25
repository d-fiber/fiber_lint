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
// `ExpectedDiagnostic` is not exported by the public library.
// ignore: implementation_imports
import 'package:analyzer_testing/src/analysis_rule/pub_package_resolution.dart' show ExpectedDiagnostic;
import 'package:fiber_lint/src/fixes/style/rename_boolean.dart';
import 'package:fiber_lint/src/rules/style/boolean_name_is.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(BooleanNameIsTest);
  });
}

@reflectiveTest
final class BooleanNameIsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = BooleanNameIs();
    newPackage('pigeon').addFile('lib/pigeon.dart', 'const int pigeon = 1;\n');
    super.setUp();
  }

  /// The diagnostic on the first [name] declared in [code].
  ExpectedDiagnostic _at({required String code, required String name, Pattern? correction}) =>
      lint(code.indexOf(RegExp('\\b$name\\b')), name.length, correctionContains: correction);

  Future<void> test_field() async {
    // Arrange
    const code = '''
final class Switch {
  final bool enabled;
  bool? selected;

  Switch({required this.enabled});
}
''';

    // Assert
    await assertDiagnostics(code, [
      _at(code: code, name: 'enabled', correction: "such as 'isEnabled'"),
      _at(code: code, name: 'selected'),
    ]);
  }

  Future<void> test_snakeCaseNameSuggestsNoRename() async {
    // Arrange
    const code = '''
const bool is_enabled = true;
''';

    // Assert
    await assertDiagnostics(code, [_at(code: code, name: 'is_enabled', correction: 'in camel case')]);
  }

  Future<void> test_wellNamed() async {
    // Assert
    await assertNoDiagnostics('''
final class Switch {
  final bool isEnabled;
  bool? _isSelected;
  static const bool isDebug = false;

  Switch({required this.isEnabled});

  bool get isOn => isEnabled && (_isSelected ?? isDebug);
}

bool isEven({required int value}) => value.isEven;
''');
  }

  Future<void> test_variablesAndGetters() async {
    // Arrange
    const code = '''
const bool debug = false;

bool get release => !debug;

int count(List<int> values) {
  final empty = values.isEmpty;
  for (final positive in values.map((value) => value > 0)) {
    if (positive) return 1;
  }
  return empty ? 0 : 2;
}

final class Tasks {
  List<int> values = <int>[];

  bool get loaded => values.isNotEmpty;
}
''';

    // Assert
    await assertDiagnostics(code, [
      _at(code: code, name: 'debug'),
      _at(code: code, name: 'release'),
      _at(code: code, name: 'empty'),
      _at(code: code, name: 'positive'),
      _at(code: code, name: 'loaded'),
    ]);
  }

  Future<void> test_parameters() async {
    // Arrange
    const code = '''
void save(bool force) {}

void load({required bool cached, bool? retry}) {}

final class Loader {
  final bool isCached;

  Loader({required this.isCached});

  Loader.fresh(bool refresh) : isCached = !refresh;
}

typedef OnToggle = void Function(bool on);
''';

    // Assert
    await assertDiagnostics(code, [
      _at(code: code, name: 'force'),
      _at(code: code, name: 'cached'),
      _at(code: code, name: 'retry'),
      _at(code: code, name: 'refresh'),
      _at(code: code, name: 'on'),
    ]);
  }

  Future<void> test_functionsAndMethods() async {
    // Assert
    await assertNoDiagnostics('''
bool contains({required List<int> values, required int value}) => values.contains(value);

bool validate() => true;

final class Tasks {
  bool matches(String query) => query.isEmpty;

  bool operator <(Tasks other) => false;
}
''');
  }

  Future<void> test_closures() async {
    // Arrange
    const code = '''
int count(List<bool> flags) =>
    flags.where((value) => value).length + flags.where((bool flag) => !flag).length;
''';

    // Assert
    await assertDiagnostics(code, [_at(code: code, name: 'flag')]);
  }

  Future<void> test_patterns() async {
    // Arrange
    const code = '''
class Door {
  final bool open;
  const Door(this.open);
}

String describe(Door door) => switch (door) {
  Door(:final open) => open ? 'open' : 'closed',
};

String measure(Door door) => switch (door) {
  Door(open: final bool wide) => wide ? 'wide' : 'shut',
};
''';

    // Assert
    await assertDiagnostics(code, [_at(code: code, name: 'open'), _at(code: code, name: 'wide')]);
  }

  Future<void> test_valueHolders() async {
    // Arrange
    const code = '''
abstract class Observable<T> {
  T get value;
}

abstract class ObservableBoolean implements Observable<bool> {}

abstract class Sync {
  Observable<bool> get syncing;
  Observable<int> get count;
  Observable<bool?> get answered;
  ObservableBoolean get online;
  Stream<bool> get reachable;
  Stream<bool> watch(String key);
  Future<bool> get saved;
}
''';

    // Assert
    await assertDiagnostics(code, [
      _at(code: code, name: 'syncing'),
      _at(code: code, name: 'answered'),
      _at(code: code, name: 'online'),
      _at(code: code, name: 'reachable'),
    ]);
  }

  Future<void> test_booleanPreferences() async {
    // Arrange
    const code = '''
abstract class Observable<T> {
  T get value;
}

abstract base class Preference<T> implements Observable<T> {}

abstract base class PreferenceNullable<T extends Object> extends Preference<T?> {}

final class PreferenceBoolean extends Preference<bool> {
  @override
  bool get value => false;
}

final class PreferenceBooleanOrNull extends PreferenceNullable<bool> {
  @override
  bool? get value => null;
}

final class PreferenceInt extends Preference<int> {
  @override
  int get value => 0;
}

final PreferenceBoolean _autoSync = PreferenceBoolean();
final PreferenceBooleanOrNull _consent = PreferenceBooleanOrNull();
final PreferenceBoolean _isAutoSyncOn = PreferenceBoolean();
final PreferenceInt _launches = PreferenceInt();

void read() => print([_autoSync, _consent, _isAutoSyncOn, _launches]);
''';

    // Assert
    await assertDiagnostics(code, [_at(code: code, name: '_autoSync'), _at(code: code, name: '_consent')]);
  }

  Future<void> test_negative() async {
    // Arrange
    const code = '''
final class Tasks {
  List<int> values = <int>[];
  bool disabled = false;
  bool isNoNetwork = false;

  bool get isNotReady => values.isEmpty;

  bool get isNotEmpty => values.isNotEmpty;
}
''';

    // Assert
    await assertDiagnostics(code, [
      _at(code: code, name: 'disabled', correction: "affirmative, such as 'isEnabled'"),
      _at(code: code, name: 'isNoNetwork', correction: 'Name it in the affirmative, and negate'),
      _at(code: code, name: 'isNotReady', correction: "such as 'isReady'"),
    ]);
  }

  Future<void> test_overrides() async {
    // Arrange
    const code = '''
abstract class Toggle {
  bool get on;

  void set({required bool value});
}

final class Lamp implements Toggle {
  @override
  bool on = false;

  @override
  void set({required bool value}) => on = value;

  set lit(bool value) => on = value;
}
''';

    // Assert
    await assertDiagnostics(code, [_at(code: code, name: 'on'), _at(code: code, name: 'value')]);
  }

  Future<void> test_serializedModels() async {
    // Assert
    await assertNoDiagnostics('''
final class Json {
  const Json();
}

final class Job {
  final String name;

  const Job(this.name);
}

@Json()
final class Task {
  final bool done;

  const Task({required this.done});
}

@Job('sync')
final class SyncTask {
  final bool force;

  const SyncTask({required this.force});
}
''');
  }

  Future<void> test_external() async {
    // Assert
    await assertNoDiagnostics('''
external bool get enabled;

external void toggle(bool on);

final class Native {
  external bool visible;
}
''');
  }

  Future<void> test_generatedAndPigeonFiles() async {
    // Arrange
    final generated = newFile('$testPackageLibPath/tasks.g.dart', 'const bool done = false;\n');
    final pigeon = newFile(
      '$testPackageLibPath/battery.dart',
      "import 'package:pigeon/pigeon.dart';\n\nfinal class Battery {\n  bool charging = pigeon > 0;\n}\n",
    );

    // Assert
    await assertNoDiagnosticsInFile(generated.path);
    await assertNoDiagnosticsInFile(pigeon.path);
  }

  Future<void> test_fixRenamesTheUsesOfTheFile() async {
    // Arrange
    const code = r'''
class Switch {
  /// Whether it is on; see [enabled].
  final bool enabled;

  const Switch({required this.enabled});

  String get label => enabled ? 'On' : 'Off';
}

class Toggle extends Switch {
  const Toggle({required super.enabled});

  @override
  bool get enabled => super.enabled;
}

const Switch off = Switch(enabled: false);

String describe(Switch value) => '${value.enabled}';
''';
    await assertDiagnostics(code, [lint(code.indexOf('enabled;'), 'enabled'.length)]);

    // Act
    final fixed = await FixRunner(result).fix(RenameBoolean.new, isBulk: false);

    // Assert
    expect(fixed, code.replaceAll('enabled', 'isEnabled'));
  }

  Future<void> test_fixRenamesALocalAndItsAssignments() async {
    // Arrange
    const code = '''
int count(List<int> values) {
  var _found = false;
  for (final value in values) {
    if (value > 0) _found = true;
  }
  return _found ? 1 : 0;
}
''';
    await assertDiagnostics(code, [_at(code: code, name: '_found')]);

    // Act
    final fixed = await FixRunner(result).fix(RenameBoolean.new, isBulk: false);

    // Assert
    expect(fixed, code.replaceAll('_found', '_isFound'));
  }

  Future<void> test_fixLeavesANegativeName() async {
    // Arrange
    const code = 'const bool disabled = false;\n';
    await assertDiagnostics(code, [_at(code: code, name: 'disabled')]);

    // Act
    final fixed = await FixRunner(result).fix(RenameBoolean.new, isBulk: false);

    // Assert
    expect(fixed, code);
  }

  Future<void> test_fixCommandLeavesTheName() async {
    // Arrange
    const code = 'const bool enabled = false;\n';
    await assertDiagnostics(code, [_at(code: code, name: 'enabled')]);

    // Act
    final fixed = await FixRunner(result).fix(RenameBoolean.new);

    // Assert
    expect(fixed, code);
  }
}
