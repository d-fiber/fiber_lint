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
import 'package:fiber_lint/src/fixes/style/write_guard_on_one_line.dart';
import 'package:fiber_lint/src/rules/style/guard_on_one_line.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(GuardOnOneLineTest);
  });
}

@reflectiveTest
final class GuardOnOneLineTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = GuardOnOneLine();
    super.setUp();
  }

  Future<void> test_returnContinueAndBreak() async {
    // Arrange
    const code = '''
int first(List<int> values, bool disposed) {
  if (disposed) {
    return 0;
  }
  for (final value in values) {
    if (value < 0) {
      continue;
    }
    if (value > 9) {
      break;
    }
  }
  return 1;
}
''';

    // Assert
    await assertDiagnostics(code, [
      _block(code: code, start: '{\n    return 0'),
      _block(code: code, start: '{\n      continue'),
      _block(code: code, start: '{\n      break'),
    ]);
  }

  Future<void> test_blocksThatStay() async {
    // Arrange
    const code = '''
void save(bool disposed, int count) {
  if (disposed) {
    return;
  } else {
    count++;
  }
  if (disposed) {
    // The screen is gone.
    return;
  }
  if (count > 1) {
    count--;
    return;
  }
  if (count > 2) {
    count++;
  }
  if (count > 3) return;
  if (disposed &&
      count > 1000000000000 &&
      count < 2000000000000 &&
      count != 3000000000000) {
    return;
  }
  if (count > 4) {
    throw Exception('Too many values were given to save at once, sorry.');
  }
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_tooLongForOneLine() async {
    // Arrange
    const code = '''
String describe(bool isEmpty) {
  if (isEmpty) {
    return 'Nothing to show here yet: add a first task, give it a date, and it will appear at the top of the list';
  }
  return '';
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_ifCase() async {
    // Arrange
    const code = '''
int read(Object value) {
  if (value case final int count) {
    return count;
  }
  return 0;
}
''';

    // Assert
    await assertDiagnostics(code, [_block(code: code, start: '{\n    return count')]);
  }

  Future<void> test_fix() async {
    // Arrange
    const code = '''
void save(bool disposed) {
  if (disposed) {
    return;
  }
  save(disposed);
}
''';
    await assertDiagnostics(code, [_block(code: code, start: '{\n    return;')]);

    // Act
    final fixed = await FixRunner(result).fix(WriteGuardOnOneLine.new);

    // Assert
    expect(fixed, '''
void save(bool disposed) {
  if (disposed) return;
  save(disposed);
}
''');
  }

  Future<void> test_elseIfThatSetsAValueAbove() async {
    // Arrange
    const code = '''
enum Kind { accepted, text, refused }

Kind kindOf(List<Object> fields) {
  var kind = Kind.accepted;
  for (final field in fields) {
    if (field is String) {
      kind = Kind.text;
    } else if (field is! int) {
      return Kind.refused;
    }
  }
  return kind;
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_elseIfAfterAGuardInABlock() async {
    // Arrange
    const code = '''
String? describe(Object? variable, Object? element, bool isStatic) {
  if (variable is int) {
    if (variable > 0 || isStatic) return null;
  } else if (element is! String || !isStatic) {
    return null;
  }
  return 'the static member';
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_elseIfAfterTwoGuardsOfALoop() async {
    // Arrange
    const code = '''
int? runsFrom(Object node, int offset, int end, int bodyOffset, int bodyEnd) {
  if (node is List<int>) {
    if (bodyOffset <= offset && end <= bodyEnd) return bodyOffset;
    if (bodyEnd <= offset) return bodyEnd;
  } else if (bodyOffset < end) {
    return bodyEnd;
  }
  return null;
}
''';

    // Assert
    await assertNoDiagnostics(code);
  }

  Future<void> test_fixLeavesTheElseIfBranch() async {
    // Arrange
    const code = '''
int? read(Object node, bool isDone) {
  if (isDone) {
    return null;
  }
  if (node is int) {
    return node;
  } else if (node is String) {
    return null;
  }
  return 0;
}
''';
    await assertDiagnostics(code, [_block(code: code, start: '{\n    return null;\n  }\n  if')]);

    // Act
    final fixed = await FixRunner(result).fix(WriteGuardOnOneLine.new);

    // Assert
    expect(fixed, '''
int? read(Object node, bool isDone) {
  if (isDone) return null;
  if (node is int) {
    return node;
  } else if (node is String) {
    return null;
  }
  return 0;
}
''');
  }

  /// The diagnostic on the block of [code] that starts with [start].
  ExpectedDiagnostic _block({required String code, required String start}) {
    final offset = code.indexOf(start);
    return lint(offset, code.indexOf('}', offset) + 1 - offset);
  }
}
