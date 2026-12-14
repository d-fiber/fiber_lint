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

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:fiber_lint/src/analysis/members/field_order.dart';
import 'package:test/test.dart';

/// [content] with the fields of its first class moved to the top, as the
/// quick fix moves them.
String _moved(String content) {
  final unit = parseString(content: content).unit;
  final body = (unit.declarations.first as ClassDeclaration).body;
  final order = FieldOrder.of(members: FieldOrder.membersOf(body), content: content);
  if (order == null) return content;
  var moved = content;
  for (final removal in order.removals.reversed) {
    moved = moved.replaceRange(removal.offset, removal.end, '');
  }
  return moved.replaceRange(order.offset, order.offset, order.text);
}

void main() {
  group('FieldOrder', () {
    test('moves the fields with their comments, in order', () {
      // Arrange
      const content = '''
final class CounterState {
  /// The state of a fresh screen.
  CounterState({required this.count});

  /// How many times the button was tapped.
  int count;

  bool get isEmpty => count == 0;

  // Read by the view only.
  String? label;
}
''';

      // Act
      final moved = _moved(content);

      // Assert
      expect(moved, '''
final class CounterState {
  /// How many times the button was tapped.
  int count;

  // Read by the view only.
  String? label;

  /// The state of a fresh screen.
  CounterState({required this.count});

  bool get isEmpty => count == 0;

}
''');
    });

    test('keeps a group of fields together', () {
      // Arrange
      const content = '''
final class Note {
  const Note({required this.id, required this.text});

  final int id;
  final String text;
}
''';

      // Act
      final moved = _moved(content);

      // Assert
      expect(moved, '''
final class Note {
  final int id;
  final String text;

  const Note({required this.id, required this.text});

}
''');
    });

    test('moves a field written on the line of a constructor', () {
      // Arrange
      const content = '''
final class Counter { Counter(this.count); int count; }
''';

      // Act
      final moved = _moved(content);

      // Assert
      expect(moved, '''
final class Counter { int count;

Counter(this.count); }
''');
    });

    test('keeps the member written after a misplaced field', () {
      // Arrange
      const content = '''
final class Counter {
  Counter(this.count);

  int count; void reset() => count = 0;
}
''';

      // Act
      final moved = _moved(content);

      // Assert
      expect(moved, '''
final class Counter {
  int count;

  Counter(this.count);

void reset() => count = 0;
}
''');
    });

    test('leaves fields that come first', () {
      // Arrange
      const content = '''
final class Counter {
  int count = 0;

  void increment() => count++;
}
''';

      // Act
      final order = FieldOrder.of(
        members: FieldOrder.membersOf((parseString(content: content).unit.declarations.first as ClassDeclaration).body),
        content: content,
      );

      // Assert
      expect(order, isNull);
    });
  });
}
