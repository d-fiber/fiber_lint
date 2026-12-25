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
import 'package:fiber_lint/src/fixes/parameters/write_parameters_named.dart';
import 'package:fiber_lint/src/rules/parameters/named_parameters_from_two.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NamedParametersFromTwoTest);
  });
}

@reflectiveTest
final class NamedParametersFromTwoTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NamedParametersFromTwo();
    super.setUp();
  }

  Future<void> _assertParameters({required String code, required String parameters}) =>
      assertDiagnostics(code, [lint(code.indexOf(parameters), parameters.length)]);

  Future<void> test_function() async {
    // Arrange
    const code = 'void move(String task, int index) {}\n';

    // Assert
    await _assertParameters(code: code, parameters: '(String task, int index)');
  }

  Future<void> test_optionalPositional() async {
    // Arrange
    const code = 'void move(String task, [int index = 0]) {}\n';

    // Assert
    await _assertParameters(code: code, parameters: '(String task, [int index = 0])');
  }

  Future<void> test_method() async {
    // Arrange
    const code = '''
class Tasks {
  void move(String task, int index) {}
}
''';

    // Assert
    await _assertParameters(code: code, parameters: '(String task, int index)');
  }

  Future<void> test_constructor() async {
    // Arrange
    const code = '''
class Point {
  const Point(this.x, this.y);

  final int x;
  final int y;
}
''';

    // Assert
    await _assertParameters(code: code, parameters: '(this.x, this.y)');
  }

  Future<void> test_namedFromTwo() async {
    // Arrange
    const code = '''
void move({required String task, required int index}) {}
void remove(String task) {}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_positionalNextToNamed() async {
    // Arrange
    const code = 'void insert(String task, {required int index}) {}\n';
    const parameters = '(String task, {required int index})';

    // Assert
    await assertDiagnostics(code, [
      lint(
        code.indexOf(parameters),
        parameters.length,
        messageContainsAll: <Pattern>['2 parameters, 1 of them positional'],
        correctionContains: 'insert({required String task, required int index})',
      ),
    ]);
  }

  Future<void> test_fixWritesTheDeclarationsAndTheCalls() async {
    // Arrange
    const code = '''
abstract interface class Tasks {
  void move(String task, int index);
}

final class TasksImpl implements Tasks {
  @override
  void move(String task, int index) {}
}

final class Slot {
  final String task;
  final int index;

  const Slot(this.task, [this.index = 0]);
}

void run(Tasks tasks, TasksImpl impl) {
  tasks.move('a', 1);
  impl.move(
    'b',
    2,
  );
  print(const Slot('c'));
}
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('(String task, int index);'), '(String task, int index)'.length),
      lint(code.indexOf('(this.task, [this.index = 0])'), '(this.task, [this.index = 0])'.length),
      lint(code.indexOf('(Tasks tasks, TasksImpl impl)'), '(Tasks tasks, TasksImpl impl)'.length),
    ]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParametersNamed.new);

    // Assert
    expect(fixed, contains('  void move({required String task, required int index});\n'));
    expect(fixed, contains('  void move({required String task, required int index}) {}\n'));
    expect(fixed, contains("  tasks.move(task: 'a', index: 1);\n"));
    expect(fixed, contains("  impl.move(\n    task: 'b',\n    index: 2,\n  );\n"));
  }

  Future<void> test_fixKeepsTheDefaultValue() async {
    // Arrange
    const code = '''
final class Slot {
  final String task;
  final int index;

  const Slot(this.task, [this.index = 0]);
}

void run() => print(const Slot('c'));
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('(this.task, [this.index = 0])'), '(this.task, [this.index = 0])'.length),
    ]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParametersNamed.new);

    // Assert
    expect(fixed, contains('  const Slot({required this.task, this.index = 0});\n'));
    expect(fixed, contains("print(const Slot(task: 'c'))"));
  }

  Future<void> test_fixFollowsSuperParameters() async {
    // Arrange
    const code = '''
class Base {
  final String task;
  final int index;

  Base(this.task, this.index);
}

class Child extends Base {
  Child(super.task, super.index);
}

Child make() => Child('a', 1);
''';
    await assertDiagnostics(code, [lint(code.indexOf('(this.task, this.index)'), '(this.task, this.index)'.length)]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParametersNamed.new);

    // Assert
    expect(fixed, contains('  Base({required this.task, required this.index});\n'));
    expect(fixed, contains('  Child({required super.task, required super.index});\n'));
    expect(fixed, contains("Child make() => Child(task: 'a', index: 1);\n"));
  }

  Future<void> test_fixIsNotOfferedWhenAnOverrideRenames() async {
    // Arrange
    const code = '''
abstract interface class Tasks {
  void move(String task, int index);
}

final class TasksImpl implements Tasks {
  @override
  void move(String item, int index) {}
}
''';
    await assertDiagnostics(code, [lint(code.indexOf('(String task, int index)'), '(String task, int index)'.length)]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParametersNamed.new);

    // Assert
    expect(fixed, code);
  }

  Future<void> test_override() async {
    // Arrange
    const code = '''
abstract class Mover {
  void move({required String task, required int index});
  bool compare(Object a, Object b);
}

class Tasks implements Mover {
  @override
  void move({required String task, required int index}) {}

  @override
  bool compare(Object a, Object b) => a == b;
}
''';

    // Assert
    await _assertParameters(code: code, parameters: '(Object a, Object b)');
  }

  Future<void> test_operatorAndCallback() async {
    // Arrange
    const code = '''
class Grid {
  void operator []=(int index, String value) {}
}

final int Function(int, int) add = (a, b) => a + b;
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_external() async {
    // Arrange
    const code = '''
external int add(int a, int b);

class Native {
  external Native(int handle, int size);

  external int multiply(int a, int b);
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_overrideThroughAMixinConstraint() async {
    // Arrange
    const code = '''
abstract class Mover {
  void move({required String task, required int index});
  bool compare(Object a, Object b);
}

mixin Sorting on Mover {
  bool compare(Object a, Object b) => a == b;
}
''';

    // Assert
    await _assertParameters(code: code, parameters: '(Object a, Object b)');
  }

  Future<void> test_localFunction() async {
    // Arrange
    const code = '''
int total() {
  int add(int a, int b) => a + b;
  return add(1, 2);
}
''';

    // Assert
    await _assertParameters(code: code, parameters: '(int a, int b)');
  }

  Future<void> test_comparatorShape() async {
    // Arrange
    const code = '''
int compare(String a, String b) => a.length - b.length;

final class Sorter {
  static int byLength(String a, String b) => a.length - b.length;
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_passedAsAValue() async {
    // Arrange
    const code = r'''
int add(int total, int value) => total + value;

String join(String a, int b) => '$a$b';

final class Totals {
  static double sum(double a, int b) => a + b;
}

int apply(int Function(int, int) step) => step(1, 2);

int total() => apply(add);

final String Function(String, int) joiner = join;

double fold(double Function(double, int) step) => step(0, 1);

double all() => fold(Totals.sum);
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_onlyCalled() async {
    // Arrange
    const code = r'''
String label(String name, int count) => '$name $count';

final class Labels {
  static String of(String name, int count) => '$name $count';
}

String first() => label('a', 1) + Labels.of('b', 2);
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('(String name, int count) =>'), 24),
      lint(code.lastIndexOf('(String name, int count) =>'), 24),
    ]);
  }

  Future<void> test_correctionWritesTheParametersNamed() async {
    // Arrange
    const code = 'void move(String task, [int index = 0]) {}\n';
    const parameters = '(String task, [int index = 0])';

    // Assert
    await assertDiagnostics(code, [
      lint(
        code.indexOf(parameters),
        parameters.length,
        correctionContains: 'move({required String task, int index = 0})',
      ),
    ]);
  }

  Future<void> test_constructorOfAServiceIsLeftAlone() async {
    // Arrange
    const code = r'''
final class Service {
  const Service();
}

final class Clock {}

final class Sync {}

@Service()
final class TaskServiceImpl {
  final Clock _clock;
  final Sync _sync;

  TaskServiceImpl(this._clock, this._sync);

  void run() => print('$_clock $_sync');
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }
}
