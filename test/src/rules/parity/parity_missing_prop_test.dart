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

import 'package:fiber_lint/src/fixes/parity/write_parity_props.dart';
import 'package:fiber_lint/src/rules/parity/parity_missing_prop.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/parity_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ParityMissingPropTest);
    defineReflectiveTests(ParityMissingPropOnParity2Test);
  });
}

@reflectiveTest
final class ParityMissingPropTest extends ParityRuleTest {
  @override
  void setUp() {
    rule = ParityMissingProp();
    super.setUp();
  }

  Future<void> test_everyField() async {
    // Arrange
    final source = code('''
final class Task with Parity {
  static const int limit = 3;
  final String id;
  final String title;
  @ParityIgnore()
  final int reads;

  const Task({required this.id, required this.title, this.reads = 0});

  int get length => title.length;

  @override
  void props(ParityProps props) => props
    ..value(name: 'id', value: id)
    ..value(name: 'title', value: this.title);
}
''');

    // Assert
    await assertNoDiagnostics(source);
  }

  Future<void> test_fieldLeftOut() async {
    // Arrange
    final source = code('''
final class Task with Parity {
  final String id;
  final String title;
  final bool done;

  const Task({required this.id, required this.title, required this.done});

  @override
  void props(ParityProps props) => props.value(name: 'id', value: id);
}
''');
    await assertDiagnostics(source, [lint(source.indexOf('title;'), 5), lint(source.indexOf('done;'), 4)]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParityProps.new);

    // Assert
    expect(
      fixed,
      code('''
final class Task with Parity {
  final String id;
  final String title;
  final bool done;

  const Task({required this.id, required this.title, required this.done});

  @override
  void props(ParityProps props) => props
    ..value(name: 'id', value: id)
    ..value(name: 'title', value: title)
    ..value(name: 'done', value: done);
}
'''),
    );
  }

  Future<void> test_subclassThatKeepsTheProps() async {
    // Arrange
    final source = code('''
class Point with Parity {
  final int x;

  const Point(this.x);

  @override
  void props(ParityProps props) => props.value(name: 'x', value: x);
}

final class ColoredPoint extends Point {
  final String color;

  const ColoredPoint(super.x, this.color);
}
''');
    await assertDiagnostics(source, [lint(source.indexOf('color;'), 5)]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParityProps.new);

    // Assert
    expect(
      fixed,
      code('''
class Point with Parity {
  final int x;

  const Point(this.x);

  @override
  void props(ParityProps props) => props.value(name: 'x', value: x);
}

final class ColoredPoint extends Point {
  final String color;

  const ColoredPoint(super.x, this.color);

  @override
  void props(ParityProps props) {
    super.props(props);
    props.value(name: 'color', value: color);
  }
}
'''),
    );
  }

  Future<void> test_subclassThatCallsSuper() async {
    // Arrange
    final source = code('''
class Point with Parity {
  final int x;

  const Point(this.x);

  @override
  void props(ParityProps props) => props.value(name: 'x', value: x);
}

final class ColoredPoint extends Point {
  final String color;

  const ColoredPoint(super.x, this.color);

  @override
  void props(ParityProps props) {
    super.props(props);
    props.value(name: 'color', value: color);
  }
}
''');

    // Assert
    await assertNoDiagnostics(source);
  }

  Future<void> test_subclassThatForgetsTheInheritedFields() async {
    // Arrange
    final source = code('''
class Point with Parity {
  final int x;

  const Point(this.x);

  @override
  void props(ParityProps props) => props.value(name: 'x', value: x);
}

final class ColoredPoint extends Point {
  final String color;

  const ColoredPoint(super.x, this.color);

  @override
  void props(ParityProps props) => props.value(name: 'color', value: color);
}
''');
    final props = source.lastIndexOf('props(ParityProps');
    await assertDiagnostics(source, [lint(props, 5)]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParityProps.new);

    // Assert
    expect(fixed, contains("=> props\n    ..value(name: 'color', value: color)\n    ..value(name: 'x', value: x);"));
  }

  Future<void> test_mixinOnAnotherClass() async {
    // Arrange
    final source = code('''
abstract class Entity {
  final String kind = 'entity';
}

final class Tag extends Entity with Parity {
  final String name;
  final String? color;

  Tag(this.name, this.color);

  @override
  void props(ParityProps props) => props.value(name: 'name', value: name);
}
''');

    // Assert
    await assertDiagnostics(source, [lint(source.indexOf('color;'), 5)]);
  }

  Future<void> test_abstractClassWithoutProps() async {
    // Arrange
    final source = code('''
abstract class Shape with Parity {
  final String label;

  const Shape(this.label);
}

final class Circle extends Shape {
  final double radius;

  const Circle(super.label, this.radius);

  @override
  void props(ParityProps props) => props.value(name: 'radius', value: radius);
}
''');

    // Assert
    await assertDiagnostics(source, [lint(source.lastIndexOf('props(ParityProps'), 5)]);
  }

  Future<void> test_privateField() async {
    // Arrange
    final source = code('''
final class Cart with Parity {
  final List<String> _items;

  const Cart(this._items);

  List<String> get items => _items;

  @override
  void props(ParityProps props) {}
}
''');
    await assertDiagnostics(source, [lint(source.indexOf('_items;'), 6)]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParityProps.new);

    // Assert
    expect(fixed, contains("void props(ParityProps props) => props.value(name: 'items', value: _items);"));
  }

  Future<void> test_notParity() async {
    // Arrange
    final source = code('''
final class Plain {
  final int x;

  const Plain(this.x);

  void props(ParityProps props) {}
}
''');

    // Assert
    await assertNoDiagnostics(source);
  }

  Future<void> test_subclassWithTwoFields() async {
    // Arrange
    final source = code('''
class Point with Parity {
  final int x;

  const Point(this.x);

  @override
  void props(ParityProps props) => props.value(name: 'x', value: x);
}

final class Label extends Point {
  final String text;
  final String color;

  const Label(super.x, {required this.text, required this.color});
}
''');
    await assertDiagnostics(source, [lint(source.indexOf('text;'), 4), lint(source.indexOf('color;'), 5)]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParityProps.new);

    // Assert
    expect(
      fixed,
      contains('''
  @override
  void props(ParityProps props) {
    super.props(props);
    props
      ..value(name: 'text', value: text)
      ..value(name: 'color', value: color);
  }
'''),
    );
  }

  Future<void> test_blockBodyWithStatements() async {
    // Arrange
    final source = code('''
final class Task with Parity {
  final String id;
  final String title;

  const Task({required this.id, required this.title});

  @override
  void props(ParityProps props) {
    props.value(name: 'id', value: id);
    props.value(name: 'title', value: title);
  }
}
''');

    // Assert
    await assertNoDiagnostics(source);
  }
}

/// `parity_missing_prop` and its fix in a package still on fiber_parity 2.
@reflectiveTest
final class ParityMissingPropOnParity2Test extends ParityRuleTest {
  @override
  bool get isOnParity2 => true;

  @override
  void setUp() {
    rule = ParityMissingProp();
    super.setUp();
  }

  Future<void> test_propsInOrderAreRead() async {
    // Assert
    await assertNoDiagnostics(
      code('''
final class Task with Parity {
  final String id;
  final String title;

  const Task({required this.id, required this.title});

  @override
  void props(ParityProps props) => props
    ..value('id', id)
    ..value('title', title);
}
'''),
    );
  }

  Future<void> test_fixWritesTheNameAndTheValueInOrder() async {
    // Arrange
    final source = code('''
final class Task with Parity {
  final String id;
  final String title;

  const Task({required this.id, required this.title});

  @override
  void props(ParityProps props) => props.value('id', id);
}
''');
    await assertDiagnostics(source, [lint(source.indexOf('title;'), 5)]);

    // Act
    final fixed = await FixRunner(result).fix(WriteParityProps.new);

    // Assert
    expect(
      fixed,
      code('''
final class Task with Parity {
  final String id;
  final String title;

  const Task({required this.id, required this.title});

  @override
  void props(ParityProps props) => props
    ..value('id', id)
    ..value('title', title);
}
'''),
    );
  }
}
