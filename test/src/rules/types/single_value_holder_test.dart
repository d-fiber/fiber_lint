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
import 'package:fiber_lint/src/rules/types/single_value_holder.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(SingleValueHolderTest);
  });
}

@reflectiveTest
final class SingleValueHolderTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = SingleValueHolder();
    super.setUp();
  }

  Future<void> _assertAt({required String code, required String name}) =>
      assertDiagnostics(code, [lint(code.indexOf(name), name.length)]);

  Future<void> test_enumWithOneValue() async {
    // Arrange
    const code = '''
final class Id {
  final String value;

  const Id(this.value);
}

enum AddTaskAction {
  save(Id('save_task'));

  final Id id;

  const AddTaskAction(this.id);
}
''';

    // Assert
    await _assertAt(code: code, name: 'AddTaskAction');
  }

  Future<void> test_enumWithTwoValues() async {
    // Arrange
    const code = 'enum Mode { light, dark }\n';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_enumThatImplementsAType() async {
    // Arrange
    const code = '''
abstract interface class Shape {}

enum Circle implements Shape { unit }
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_classWithOneFinalField() async {
    // Arrange
    const code = '''
class Example {
  final String exampleKey = 'test';
}
''';

    // Assert
    await _assertAt(code: code, name: 'Example');
  }

  Future<void> test_classWithOneStaticConstant() async {
    // Arrange
    const code = '''
abstract final class Keys {
  static const String example = 'test';

  Keys._();
}
''';

    // Assert
    await _assertAt(code: code, name: 'Keys');
  }

  Future<void> test_classWithTwoConstants() async {
    // Arrange
    const code = '''
abstract final class Keys {
  static const String first = 'a';
  static const String second = 'b';
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_realClasses() async {
    // Arrange
    const code = r'''
class Counter {
  int count = 0;
}

class Named {
  final String name;

  const Named(this.name);
}

class Greeter {
  final String greeting = 'Hello';

  String greet(String name) => '$greeting $name';
}

class Base {}

class Child extends Base {
  final String tag = 'child';
}

class Later {
  late final String value;
}

class Pair {
  static const int first = 1;
  final int second = 2;
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }
}
