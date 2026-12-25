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
import 'package:fiber_lint/src/fixes/parameters/write_parameter_positional.dart';
import 'package:fiber_lint/src/rules/parameters/single_parameter_positional.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(SingleParameterPositionalTest);
  });
}

@reflectiveTest
final class SingleParameterPositionalTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = SingleParameterPositional();
    newPackage('pigeon').addFile('lib/pigeon.dart', 'const int pigeon = 1;\n');
    super.setUp();
  }

  Future<void> _assertParameters({required String code, required String parameters}) =>
      assertDiagnostics(code, [lint(code.indexOf(parameters), parameters.length)]);

  Future<void> test_function() async {
    // Arrange
    const code = 'void allowMetered({required bool isAllowed}) {}\n';

    // Assert
    await _assertParameters(code: code, parameters: '({required bool isAllowed})');
  }

  Future<void> test_method() async {
    // Arrange
    const code = '''
abstract interface class SyncService {
  Future<void> setMeteredSyncAllowed({required bool isAllowed});
}
''';

    // Assert
    await _assertParameters(code: code, parameters: '({required bool isAllowed})');
  }

  Future<void> test_constructor() async {
    // Arrange
    const code = '''
class Point {
  const Point({required this.x});

  final int x;
}

class Size {
  const Size.square({required int side}) : width = side;

  final int width;
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('({required this.x})'), '({required this.x})'.length),
      lint(code.indexOf('({required int side})'), '({required int side})'.length),
    ]);
  }

  Future<void> test_positionalOrNamedFromTwo() async {
    // Arrange
    const code = '''
void allow(bool isAllowed) {}
void move({required String task, required int index}) {}
void insert(String task, {required int index}) {}
void close() {}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_optionalNamed() async {
    // Arrange
    const code = '''
void close({bool isForced = false}) {}
void cancel({String? reason}) {}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_superParameter() async {
    // Arrange
    const code = '''
class Base {
  const Base({required this.id});

  final int id;
}

class Task extends Base {
  const Task({required super.id});
}
''';

    // Assert
    await _assertParameters(code: code, parameters: '({required this.id})');
  }

  Future<void> test_override() async {
    // Arrange
    const code = '''
abstract class Sync {
  void allow({required bool isAllowed});
}

class LocalSync implements Sync {
  @override
  void allow({required bool isAllowed}) {}
}
''';

    // Assert
    await _assertParameters(code: code, parameters: '({required bool isAllowed})');
  }

  Future<void> test_operatorSetterExternalAndRedirect() async {
    // Arrange
    const code = '''
external void allow({required bool isAllowed});

class Task {
  Task(this.id);

  factory Task.of({required int id}) = Task.withId;

  Task.withId({required this.id});

  final int id;

  set value(int value) {}
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_unnamedRedirectTarget() async {
    // Arrange
    const code = '''
abstract class Subtitle {
  const Subtitle();

  const factory Subtitle.rich({required List<String> items}) = _RichSubtitle;
}

final class _RichSubtitle extends Subtitle {
  const _RichSubtitle({required this.items});

  final List<String> items;
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_passedAsAValue() async {
    // Arrange
    const code = '''
void allow({required bool isAllowed}) {}

void run(void Function({required bool isAllowed}) step) => step(isAllowed: true);

void all() => run(allow);
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_builtByName() async {
    // Arrange
    const code = '''
class Table {
  const Table();
}

class NavigatorView {
  const NavigatorView();
}

@Table()
class Task {
  const Task({required this.id});

  final int id;
}

@NavigatorView()
class TaskView {
  const TaskView({required this.id});

  final int id;
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_logGroups() async {
    // Arrange
    const code = '''
class Log {
  const Log();
}

class InfoLog {
  const InfoLog(this.message);

  final String message;
}

@Log()
abstract class TasksLog {
  @InfoLog('Loaded {count} tasks.')
  void loaded({required int count});
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_analyticsGroups() async {
    // Arrange
    const code = '''
class Analytics {
  const Analytics({required this.tag, this.name});

  final String tag;
  final String? name;
}

class Track {
  const Track();
}

@Analytics(tag: 'payment')
abstract class PaymentAnalytics {
  @Track()
  void succeeded({required int amountCents});
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_pigeonFile() async {
    // Arrange
    const code = '''
// ignore: unused_import
import 'package:pigeon/pigeon.dart';

abstract class BatteryApi {
  int level({required int unit});
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_generatedFile() async {
    // Arrange
    final generated = newFile('$testPackageLibPath/tasks.g.dart', 'void allow({required bool isAllowed}) {}\n');

    // Assert
    await assertNoDiagnosticsInFile(generated.path);
  }

  Future<void> test_fixWritesTheDeclarationAndTheCalls() async {
    // Arrange
    const code = '''
abstract interface class SyncService {
  Future<void> setMeteredSyncAllowed({required bool isAllowed});
}

final class SyncServiceImpl implements SyncService {
  @override
  Future<void> setMeteredSyncAllowed({required bool isAllowed}) async {}
}

Future<void> allow(SyncService sync, SyncServiceImpl impl) async {
  await sync.setMeteredSyncAllowed(isAllowed: true);
  await impl.setMeteredSyncAllowed(
    isAllowed: false,
  );
}
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('({required bool isAllowed})'), '({required bool isAllowed})'.length),
    ]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParameterPositional.new);

    // Assert
    expect(fixed, '''
abstract interface class SyncService {
  Future<void> setMeteredSyncAllowed(bool isAllowed);
}

final class SyncServiceImpl implements SyncService {
  @override
  Future<void> setMeteredSyncAllowed(bool isAllowed) async {}
}

Future<void> allow(SyncService sync, SyncServiceImpl impl) async {
  await sync.setMeteredSyncAllowed(true);
  await impl.setMeteredSyncAllowed(
    false,
  );
}
''');
  }

  Future<void> test_fixFollowsSuperParameters() async {
    // Arrange
    const code = '''
class Base {
  const Base({required this.id});

  final int id;
}

class Task extends Base {
  const Task({required super.id, this.title = ''});

  final String title;
}

const Base base = Base(id: 1);
const Task task = Task(title: 'a', id: 2);
''';
    await assertDiagnostics(code, [lint(code.indexOf('({required this.id})'), '({required this.id})'.length)]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParameterPositional.new);

    // Assert
    expect(fixed, '''
class Base {
  const Base(this.id);

  final int id;
}

class Task extends Base {
  const Task(super.id, {this.title = ''});

  final String title;
}

const Base base = Base(1);
const Task task = Task(title: 'a', 2);
''');
  }

  Future<void> test_fixChangesTheOtherFiles() async {
    // Arrange
    final other = newFile('$testPackageLibPath/caller.dart', '''
import 'package:test/test.dart';

final class LocalSync implements Sync {
  @override
  void allow({required bool isAllowed}) {}
}

void run(Sync sync) => sync.allow(isAllowed: true);
''');
    const code = '''
abstract class Sync {
  void allow({required bool isAllowed});
}
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('({required bool isAllowed})'), '({required bool isAllowed})'.length),
    ]);

    // Act
    final files = await FixRunner(result).fixFiles(WriteParameterPositional.new);

    // Assert
    expect(files[result.path], '''
abstract class Sync {
  void allow(bool isAllowed);
}
''');
    expect(files[other.path], '''
import 'package:test/test.dart';

final class LocalSync implements Sync {
  @override
  void allow(bool isAllowed) {}
}

void run(Sync sync) => sync.allow(true);
''');
  }

  Future<void> test_correctionWritesTheParameterPositional() async {
    // Arrange
    const code = 'void close({required bool isForced}) {}\n';
    const parameters = '({required bool isForced})';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf(parameters), parameters.length, correctionContains: 'close(bool isForced)'),
    ]);
  }
}
