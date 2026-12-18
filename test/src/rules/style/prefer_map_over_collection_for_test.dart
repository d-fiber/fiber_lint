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
import 'package:fiber_lint/src/fixes/style/write_map.dart';
import 'package:fiber_lint/src/rules/style/prefer_map_over_collection_for.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(PreferMapOverCollectionForTest);
  });
}

@reflectiveTest
final class PreferMapOverCollectionForTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = PreferMapOverCollectionFor();
    super.setUp();
  }

  Future<String> _fixed(String code, {required String literal}) async {
    await assertDiagnostics(code, [lint(code.indexOf(literal), literal.length)]);
    return FixRunner(result).fix(WriteMap.new);
  }

  Future<void> test_listWithItsType() async {
    // Arrange
    const code = '''
final class Download {
  const Download({required this.isRunning});

  final bool isRunning;

  Download paused() => const Download(isRunning: false);
}

List<Download> pauseAll(List<Download> downloads) => <Download>[
  for (final download in downloads) download.isRunning ? download.paused() : download,
];
''';

    // Act
    final fixed = await _fixed(code, literal: code.substring(code.indexOf('<Download>['), code.lastIndexOf(']') + 1));

    // Assert
    expect(
      fixed,
      contains('=> downloads.map((download) => download.isRunning ? download.paused() : download).toList();'),
    );
  }

  Future<void> test_set() async {
    // Arrange
    const code = 'Set<int> lengths(List<String> names) => {for (final name in names) name.length};\n';

    // Act
    final fixed = await _fixed(code, literal: '{for (final name in names) name.length}');

    // Assert
    expect(fixed, 'Set<int> lengths(List<String> names) => names.map((name) => name.length).toSet();\n');
  }

  Future<void> test_typeArgumentKeptWhenNeeded() async {
    // Arrange
    const code = 'List<Object> titles(List<String> names) => <Object>[for (final name in names) name];\n';

    // Act
    final fixed = await _fixed(code, literal: '<Object>[for (final name in names) name]');

    // Assert
    expect(fixed, 'List<Object> titles(List<String> names) => names.map<Object>((name) => name).toList();\n');
  }

  Future<void> test_iterableInParenthesesAndTypedVariable() async {
    // Arrange
    const code = 'List<int> lengths(List<String>? names) => [for (final String name in names ?? []) name.length];\n';

    // Act
    final fixed = await _fixed(code, literal: '[for (final String name in names ?? []) name.length]');

    // Assert
    expect(
      fixed,
      'List<int> lengths(List<String>? names) => (names ?? []).map((String name) => name.length).toList();\n',
    );
  }

  Future<void> test_moreThanAMap() async {
    // Arrange
    const code = '''
List<int> filtered(List<int> values) => [for (final value in values) if (value > 0) value];
List<int> spread(List<List<int>> values) => [for (final value in values) ...value];
List<int> nested(List<List<int>> values) => [for (final row in values) for (final value in row) value];
List<int> more(List<int> values) => [0, for (final value in values) value];
Map<int, int> byValue(List<int> values) => {for (final value in values) value: value};
Future<List<int>> waited(List<Future<int>> values) async => [for (final value in values) await value];
List<int> counted(int count) => [for (var index = 0; index < count; index++) index];
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_awaitInAClosureIsAllowed() async {
    // Arrange
    const code = '''
List<Future<int>> later(List<Future<int>> values) => [for (final value in values) () async => await value].map((call) => call()).toList();
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('[for'), '[for (final value in values) () async => await value]'.length),
    ]);
  }

  Future<void> test_tearOffOfAFunction() async {
    // Arrange
    const code = '''
int twice(int value) => value * 2;

List<int> doubled(List<int> all) => [for (final value in all) twice(value)];
''';

    // Act
    final fixed = await _fixed(code, literal: '[for (final value in all) twice(value)]');

    // Assert
    expect(fixed, contains('List<int> doubled(List<int> all) => all.map(twice).toList();'));
  }

  Future<void> test_tearOffOfAnInstanceMethod() async {
    // Arrange
    const code = '''
final class Others {
  int plusOne(int value) => value + 1;

  List<int> next(List<int> all) => [for (final value in all) plusOne(value)];
}
''';

    // Act
    final fixed = await _fixed(code, literal: '[for (final value in all) plusOne(value)]');

    // Assert
    expect(fixed, contains('=> all.map(plusOne).toList();'));
  }

  Future<void> test_tearOffOfAStaticAndAnInstanceMethod() async {
    // Arrange
    const code = '''
final class Values {
  static int half(int value) => value ~/ 2;

  int plusOne(int value) => value + 1;

  List<int> halved(List<int> all) => [for (final value in all) Values.half(value)];
}

final class Others {
  int plusOne(int value) => value + 1;

  List<int> next(List<int> all) => [for (final value in all) plusOne(value)];
}
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('[for (final value in all) Values'), '[for (final value in all) Values.half(value)]'.length),
      lint(code.indexOf('[for (final value in all) plusOne'), '[for (final value in all) plusOne(value)]'.length),
    ]);

    // Act
    final fixed = await FixRunner(result).fix(WriteMap.new);

    // Assert
    expect(fixed, contains('=> all.map(Values.half).toList();'));
  }

  Future<void> test_lambdaKeptWhenATearOffCouldChangeTheCall() async {
    // Arrange
    const code = '''
final class Counter {
  int add(int value) => value;
}

T same<T>(T value) => value;

final class Box {
  const Box(this.value);

  final int value;
}

Counter counter = Counter();

List<int> added(List<int> all) => [for (final value in all) counter.add(value)];
''';

    // Act
    final fixed = await _fixed(code, literal: '[for (final value in all) counter.add(value)]');

    // Assert
    expect(fixed, contains('=> all.map((value) => counter.add(value)).toList();'));
  }

  Future<void> test_tearOffOfAGenericFunction() async {
    // Arrange
    const code = '''
T same<T>(T value) => value;

List<int> kept(List<int> all) => [for (final value in all) same(value)];
''';

    // Act
    final fixed = await _fixed(code, literal: '[for (final value in all) same(value)]');

    // Assert
    expect(fixed, contains('=> all.map(same).toList();'));
  }

  Future<void> test_tearOffOfConstructors() async {
    // Arrange
    const code = '''
final class Box {
  const Box(this.value);

  const Box.named(this.value);

  final int value;
}

List<Box> boxes(List<int> all) => [for (final value in all) Box(value)];
''';

    // Act
    final fixed = await _fixed(code, literal: '[for (final value in all) Box(value)]');

    // Assert
    expect(fixed, contains('=> all.map(Box.new).toList();'));
  }

  Future<void> test_tearOffOfANamedConstructorAndAConstKept() async {
    // Arrange
    const code = '''
final class Box {
  const Box(this.value);

  const Box.named(this.value);

  final int value;
}

List<Box> named(List<int> all) => [for (final value in all) Box.named(value)];
''';

    // Act
    final fixed = await _fixed(code, literal: '[for (final value in all) Box.named(value)]');

    // Assert
    expect(fixed, contains('=> all.map(Box.named).toList();'));
  }
}
