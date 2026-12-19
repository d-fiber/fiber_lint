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
import 'package:fiber_lint/src/fixes/style/move_fields_first.dart';
import 'package:fiber_lint/src/rules/style/fields_first.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(FieldsFirstTest);
  });
}

@reflectiveTest
final class FieldsFirstTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = FieldsFirst();
    newPackage('fiber_services').addFile(
      'lib/fiber_services.dart',
      'final class Service {\n  const Service();\n}\n\nabstract class ServiceImpl {\n  const ServiceImpl();\n}\n',
    );
    newPackage('fiber_web_services').addFile(
      'lib/fiber_web_services.dart',
      'final class Service {\n  const Service();\n}\n\nabstract class ServiceImpl {\n  const ServiceImpl();\n}\n',
    );
    super.setUp();
  }

  Future<void> test_fieldsFirst() async {
    // Arrange
    const code = '''
final class Counter {
  static const int step = 1;

  int count;

  Counter({required this.count});

  void increment() => count += step;
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_fieldBelowTheConstructor() async {
    // Arrange
    const code = '''
final class Counter {
  Counter({required this.count});

  int count;
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('count;'), 5)]);
  }

  Future<void> test_fieldBelowAMethod() async {
    // Arrange
    const code = '''
final class Counter {
  int count = 0;

  void increment() => count++;

  final int step = 1;
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('step'), 4)]);
  }

  Future<void> test_enum() async {
    // Arrange
    const code = '''
enum Size {
  small(1);

  const Size(this.factor);

  final int factor;
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('factor;'), 6)]);
  }

  Future<void> test_mixin() async {
    // Arrange
    const code = '''
mixin Counting {
  void increment() => count++;

  int count = 0;
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('count = 0'), 5)]);
  }

  Future<void> test_serviceLeftToServicesLints() async {
    // Arrange
    const code = '''
import 'package:fiber_services/fiber_services.dart';

@Service()
final class CounterServiceImpl extends ServiceImpl {
  final int _step;

  CounterServiceImpl(this._step);

  int _count = 0;

  void increment() => _count += _step;
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_webServiceLeftToServicesLints() async {
    // Arrange
    const code = '''
import 'package:fiber_web_services/fiber_web_services.dart';

final class SessionServiceImpl extends ServiceImpl {
  SessionServiceImpl();

  int _count = 0;

  void increment() => _count++;
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_classNamedLikeAServiceElsewhere() async {
    // Arrange
    const code = '''
final class ServiceImpl {}

final class CounterServiceImpl extends ServiceImpl {
  CounterServiceImpl();

  int count = 0;
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('count = 0'), 5)]);
  }

  Future<void> test_fix() async {
    // Arrange
    const code = '''
final class Counter {
  Counter({required this.count});

  /// The count so far.
  int count;
}
''';
    await assertDiagnostics(code, [lint(code.indexOf('count;'), 5)]);

    // Act
    final fixed = await FixRunner(result).fix(MoveFieldsFirst.new);

    // Assert
    expect(fixed, '''
final class Counter {
  /// The count so far.
  int count;

  Counter({required this.count});

}
''');
  }
}
