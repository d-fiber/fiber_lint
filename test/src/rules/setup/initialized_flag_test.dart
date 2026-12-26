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
import 'package:fiber_lint/src/rules/setup/initialized_flag.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(InitializedFlagTest);
  });
}

@reflectiveTest
final class InitializedFlagTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = InitializedFlag();
    newPackage('fiber_observable').addFile('lib/fiber_observable.dart', '''
abstract class Observable<T> {
  T get value;
}

abstract class ObservableBoolean extends Observable<bool> {}

mixin Initializable {
  Observable<bool> get isInitialized => throw UnsupportedError('stub');
}
''');
    newPackage('services').addFile('lib/services.dart', '''
abstract class ServiceImpl {
  Future<void> initialize();
}
''');
    super.setUp();
  }

  Future<void> test_initializeWithoutFlag() async {
    // Arrange
    const code = '''
abstract class Valkey {
  Future<void> initialize(String url);
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(
        code.indexOf('initialize'),
        'initialize'.length,
        messageContainsAll: <String>["'Valkey' has 'initialize' but no 'isInitialized'"],
        correctionContains: "Mix in 'Initializable'",
      ),
    ]);
  }

  Future<void> test_staticInitializeWithoutStaticFlag() async {
    // Arrange
    const code = '''
import 'package:fiber_observable/fiber_observable.dart';

abstract final class Logan {
  static void initialize() {}

  Observable<bool> get isInitialized;
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('initialize()'), 'initialize'.length, correctionContains: "'static Observable<bool>"),
    ]);
  }

  Future<void> test_initializeThatReturnsAValue() async {
    // Arrange
    const code = '''
import 'package:fiber_observable/fiber_observable.dart';

abstract class Alchemy {
  Observable<bool> get isInitialized;

  Future<bool> initialize();
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(
        code.indexOf('initialize()'),
        'initialize'.length,
        messageContainsAll: <String>["has an 'initialize' that returns a value"],
      ),
    ]);
  }

  Future<void> test_flagOfTheClassOfAMixinOrOfASupertype() async {
    // Assert
    await assertNoDiagnostics('''
import 'dart:async';

import 'package:fiber_observable/fiber_observable.dart';

abstract class Mailer with Initializable {
  Future<void> initialize();
}

abstract class Cache {
  ObservableBoolean get isInitialized;

  FutureOr<void> initialize();
}

abstract class MemoryCache extends Cache {
  @override
  void initialize() {}
}

abstract final class Jobs {
  static final ObservableBoolean isInitialized = _flag();

  static Future<void> initialize() async {}

  static ObservableBoolean _flag() => throw UnsupportedError('stub');
}

abstract class Store {
  final Observable<bool> isInitialized;

  Store(this.isInitialized);

  void initialize() {}
}
''');
  }

  Future<void> test_boolFlagIsNotObservable() async {
    // Arrange
    const code = '''
abstract class Tables {
  bool get isInitialized;

  Future<void> initialize();
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('initialize()'), 'initialize'.length)]);
  }

  Future<void> test_overrideOfAnExternalInitialize() async {
    // Assert
    await assertNoDiagnostics('''
import 'package:services/services.dart';

final class TasksService extends ServiceImpl {
  @override
  Future<void> initialize() async {}
}
''');
  }

  Future<void> test_generatedFileIsLeftAlone() async {
    // Arrange
    final file = newFile(
      '$testPackageLibPath/tables.g.dart',
      'abstract class Tables {\n  Future<void> initialize();\n}\n',
    );

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }
}
