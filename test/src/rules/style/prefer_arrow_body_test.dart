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
import 'package:fiber_lint/src/fixes/style/convert_to_arrow_body.dart';
import 'package:fiber_lint/src/rules/style/prefer_arrow_body.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(PreferArrowBodyTest);
  });
}

/// The calls the tested code makes.
const String _api = '''
Future<void> callOther() async {}
void save() {}
void onPressed(void Function() callback) {}
void onTap(Future<void> Function() callback) {}
int count() => 1;
void onLabel(String? Function() callback) {}
void later<T>(T Function() callback) {}
Future<void>? pending;
''';

@reflectiveTest
final class PreferArrowBodyTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = PreferArrowBody();
    newPackage('flutter').addFile(
      'lib/widgets.dart',
      'abstract class Widget {\n  const Widget();\n}\n\n'
          'class Text extends Widget {\n  const Text(String data);\n}\n',
    );
    super.setUp();
  }

  Future<void> test_bodyThatReturnsAWidget() async {
    // Arrange
    const code = '''
import 'package:flutter/widgets.dart';

Widget title() {
  return const Text('Tasks');
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  /// Asserts that the rule reports nothing in [code], whatever Dart itself
  /// reports, such as a nullable function that ends without a value.
  Future<void> _assertNoLint(String code) async {
    newFile(testFilePath, code);
    final unit = await resolveFile(testFilePath);
    expect(<String>[
      for (final diagnostic in unit.diagnostics)
        if (diagnostic.diagnosticCode.lowerCaseName == rule.name) diagnostic.message,
    ], isEmpty);
  }

  /// Asserts one diagnostic on the body that starts at [start] in [code]
  /// and ends at the first `}` after it, its correction holding [message].
  Future<void> _assertBody({required String code, required String start, required String message}) {
    final offset = code.indexOf(start);
    final end = code.indexOf('}', offset) + 1;
    return assertDiagnostics(code, [lint(offset, end - offset, correctionContains: message)]);
  }

  Future<void> test_listenerThatCancelsBeforeListeningAgain() async {
    // Arrange
    const code = '''
import 'dart:async';

final class Messages {
  final Stream<int> _messages;
  StreamSubscription<int>? _pendingSub;

  Messages(this._messages);

  void listenToMessages() {
    _pendingSub?.cancel();
    _pendingSub = null;

    _pendingSub = _messages.listen(onMessages);
  }

  void onMessages(int message) {}
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_asyncFunctionThatAwaitsOneFuture() async {
    // Arrange
    const code =
        '''
${_api}Future<void> example() async {
  await callOther();
}
''';

    // Assert
    await _assertBody(code: code, start: 'async {\n  await', message: '=> callOther();');
  }

  Future<void> test_functionThatCallsOneFunction() async {
    // Arrange
    const code =
        '''
${_api}Future<void> example() {
  return callOther();
}
''';

    // Assert
    await _assertBody(code: code, start: '{\n  return', message: '=> callOther();');
  }

  Future<void> test_callbackThatCallsOneFunction() async {
    // Arrange
    const code =
        '''
${_api}void build() => onPressed(() {
  save();
});
''';

    // Assert
    await _assertBody(code: code, start: '{\n  save', message: "'=> save()'");
  }

  Future<void> test_asyncCallbackThatAwaitsOneFuture() async {
    // Arrange
    const code =
        '''
${_api}void build() => onTap(() async {
  await callOther();
});
''';

    // Assert
    await _assertBody(code: code, start: 'async {\n  await', message: "'=> callOther()'");
  }

  Future<void> test_getterThatReturnsOneValue() async {
    // Arrange
    const code = '''
final class Counter {
  int get value {
    return 1;
  }
}
''';

    // Assert
    await _assertBody(code: code, start: '{\n    return', message: '=> 1;');
  }

  Future<void> test_asyncFunctionThatReturnsOneValue() async {
    // Arrange
    const code = '''
Future<int> example() async {
  return 1;
}
''';

    // Assert
    await _assertBody(code: code, start: 'async {\n  return', message: '=> 1;');
  }

  Future<void> test_arrowBody() async {
    // Arrange
    const code =
        '''
${_api}Future<void> example() => callOther();
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_twoStatements() async {
    // Arrange
    const code =
        '''
${_api}Future<void> example() async {
  save();
  await callOther();
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_blockWithAComment() async {
    // Arrange
    const code =
        '''
${_api}void example() {
  // Saved before the screen closes.
  save();
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_oneStatementThatIsNotAnExpression() async {
    // Arrange
    const code =
        '''
${_api}void example(bool isReady) {
  if (isReady) save();
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_emptyBlock() async {
    // Arrange
    const code = '''
void example() {}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_generator() async {
    // Arrange
    const code = '''
Iterable<int> example() sync* {
  yield 1;
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_constructorBody() async {
    // Arrange
    const code =
        '''
${_api}final class Screen {
  Screen() {
    save();
  }
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_asyncCallbackThatAwaitsANullableFuture() async {
    // Arrange
    const code =
        '''
${_api}void build() => onTap(() async {
  await pending;
});
''';

    // Assert
    await _assertBody(code: code, start: 'async {\n  await pending', message: "'=> await pending'");
  }

  Future<void> test_callbackWhoseTypeRejectsTheValue() async {
    // Arrange
    const code =
        '''
${_api}void build() =>
    // ignore: body_might_complete_normally_nullable
    onLabel(() {
      count();
    });
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_callbackOfAGenericParameter() async {
    // Arrange
    const code =
        '''
${_api}void build() => later(() {
  save();
});
''';

    // Assert
    await _assertBody(code: code, start: '{\n  save', message: "'=> save()'");
  }

  Future<void> test_callbackOfAGenericParameterThatWouldReturnTheValue() async {
    // Arrange
    const code =
        '''
${_api}T run<T>(T Function() callback) => callback();

String? label() => run(() {
  count();
});
''';

    // Assert
    await _assertNoLint(code);
  }

  Future<void> test_callbackWhoseNullResultIsRead() async {
    // Arrange
    const code = '''
final List<int> stack = <int>[1, 2];

Object? pop(Object? Function() callback) => callback();

Object? popped() => pop(() {
  stack.removeLast();
});
''';

    // Assert
    await _assertNoLint(code);
  }

  Future<void> test_methodReturningDynamicOrNullable() async {
    // Assert
    await _assertNoLint('''
final class Counter {
  int value = 0;

  dynamic bump() {
    value++;
  }

  int? next() {
    value++;
  }
}
''');
  }

  Future<void> test_commentBeforeTheBlockOfAnAsyncBody() async {
    // Arrange
    const code =
        '''
${_api}Future<void> example() async /* Kept. */ {
  await callOther();
}
''';

    // Assert
    await _assertBody(code: code, start: 'async /*', message: '=> await callOther();');
  }

  Future<void> test_generatedFile() async {
    // Arrange
    final file = newFile('$testPackageLibPath/example.g.dart', 'int example() {\n  return 1;\n}\n');

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_fixDropsAsync() async {
    // Arrange
    const code =
        '''
${_api}Future<void> example() async {
  await callOther();
}
''';
    await _assertBody(code: code, start: 'async {\n  await', message: '=> callOther();');

    // Act
    final fixed = await FixRunner(result).fix(ConvertToArrowBody.new);

    // Assert
    expect(fixed, '${_api}Future<void> example() => callOther();\n');
  }

  Future<void> test_fixOfACallback() async {
    // Arrange
    const code =
        '''
${_api}void build() => onPressed(() {
  save();
});
''';
    await _assertBody(code: code, start: '{\n  save', message: "'=> save()'");

    // Act
    final fixed = await FixRunner(result).fix(ConvertToArrowBody.new);

    // Assert
    expect(fixed, '${_api}void build() => onPressed(() => save());\n');
  }
}
