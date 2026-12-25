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

import 'package:analyzer_plugin/protocol/protocol_common.dart';
import 'package:fiber_lint/src/fixer/file_fix.dart';
import 'package:test/test.dart';

FileFix _fix({required int offset, required int length}) =>
    FileFix(code: 'prefer_arrow_body', path: '/a.dart', edits: <SourceEdit>[SourceEdit(offset, length, '#')]);

void main() {
  test('edits that overlap, or insert at the same place, touch', () {
    // Arrange
    final outer = _fix(offset: 0, length: 20);
    final cases = <FileFix>[_fix(offset: 5, length: 5), _fix(offset: 20, length: 0), _fix(offset: 0, length: 0)];

    // Act
    final touches = <bool>[for (final fix in cases) outer.touches(fix)];

    // Assert
    expect(touches, <bool>[true, false, true]);
  });

  test('an edit that starts where another one ends does not touch it', () {
    // Arrange
    final first = _fix(offset: 0, length: 20);
    final next = _fix(offset: 20, length: 5);

    // Act
    final touches = <bool>[first.touches(next), next.touches(first)];

    // Assert
    expect(touches, <bool>[false, false]);
  });

  test('two insertions of indented members at the same place do not touch', () {
    // Arrange
    FileFix insertion(String text) =>
        FileFix(code: 'rule', path: '/a.dart', edits: <SourceEdit>[SourceEdit(10, 0, text)]);
    final member = insertion('\n  void first() {}\n');

    // Act
    final touches = <bool>[
      member.touches(insertion('\n  void second() {}\n')),
      member.touches(insertion('\nextension on A {}\n')),
      insertion('class A {}\n').touches(insertion('class B {}\n')),
    ];

    // Assert
    expect(touches, <bool>[false, true, true]);
  });

  test('two insertions of members of the same name at the same place touch', () {
    // Arrange
    FileFix insertion(String text) =>
        FileFix(code: 'rule', path: '/a.dart', edits: <SourceEdit>[SourceEdit(10, 0, text)]);
    final method = insertion('\n  Future<int> keepState(String key) async => 0;\n');

    // Act
    final touches = <bool>[
      method.touches(insertion('\n  Future<int> keepState() async => 1;\n')),
      method.touches(insertion('\n  Future<int> keepStates() async => 1;\n')),
      insertion('\n  int get total => 0;\n').touches(insertion('\n  int get total => 1;\n')),
      insertion('\n  T first<T>(List<T> items) => items.first;\n').touches(insertion('\n  T first<T>() => 0;\n')),
      insertion('\n  T first<T>(List<T> items) => items.first;\n').touches(insertion('\n  T last<T>() => 0;\n')),
    ];

    // Assert
    expect(touches, <bool>[true, false, true, true, false]);
  });

  test('insertions at the same place keep the order of their fixes', () {
    // Arrange
    FileFix insertion(String text) =>
        FileFix(code: 'rule', path: '/a.dart', edits: <SourceEdit>[SourceEdit(1, 0, text)]);

    // Act
    final text = FileFix.apply(content: '{}', fixes: <FileFix>[insertion('  a;'), insertion('  b;')]);

    // Assert
    expect(text, '{  a;  b;}');
  });

  test('edits of two files never touch', () {
    // Arrange
    final first = _fix(offset: 0, length: 5);
    final second = FileFix(code: 'prefer_arrow_body', path: '/b.dart', edits: <SourceEdit>[SourceEdit(0, 5, '#')]);

    // Act
    final touches = first.touches(second);

    // Assert
    expect(touches, isFalse);
  });

  test('the edits are applied from the end, so offsets stay right', () {
    // Arrange
    final fixes = <FileFix>[_fix(offset: 0, length: 3), _fix(offset: 6, length: 3)];

    // Act
    final text = FileFix.apply(content: 'abcdefghi', fixes: fixes);

    // Assert
    expect(text, '#def#');
  });

  test('a fix that writes the code back as it is changes nothing', () {
    // Arrange
    final same = FileFix(code: 'prefer_arrow_body', path: '/a.dart', edits: <SourceEdit>[SourceEdit(1, 2, 'bc')]);
    final other = FileFix(code: 'prefer_arrow_body', path: '/a.dart', edits: <SourceEdit>[SourceEdit(1, 2, 'xy')]);

    // Act
    final changes = <bool>[same.changes('abcd'), other.changes('abcd')];

    // Assert
    expect(changes, <bool>[false, true]);
  });
}
