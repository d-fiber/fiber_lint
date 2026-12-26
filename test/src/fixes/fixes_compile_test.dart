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

import 'package:fiber_lint/src/fixes/parameters/rename_to_wildcard.dart';
import 'package:fiber_lint/src/fixes/parameters/write_parameter_positional.dart';
import 'package:fiber_lint/src/fixes/parameters/write_parameters_named.dart';
import 'package:fiber_lint/src/fixes/parity/write_parity_props.dart';
import 'package:fiber_lint/src/fixes/style/add_extension_suffix.dart';
import 'package:fiber_lint/src/fixes/style/rename_boolean.dart';
import 'package:fiber_lint/src/fixes/style/write_guard_on_one_line.dart';
import 'package:fiber_lint/src/fixes/style/write_map.dart';
import 'package:fiber_lint/src/rules/parameters/named_parameters_from_two.dart';
import 'package:fiber_lint/src/rules/parameters/single_parameter_positional.dart';
import 'package:fiber_lint/src/rules/parameters/unused_callback_parameter.dart';
import 'package:fiber_lint/src/rules/parity/parity_missing_prop.dart';
import 'package:fiber_lint/src/rules/style/boolean_name_is.dart';
import 'package:fiber_lint/src/rules/style/extension_name_suffix.dart';
import 'package:fiber_lint/src/rules/style/guard_on_one_line.dart';
import 'package:fiber_lint/src/rules/style/prefer_map_over_collection_for.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../support/fix_check.dart';

const String _parityStub = '''
mixin Parity {
  void props(ParityProps props);
}

abstract interface class ParityProps {
  void value({required String name, required Object? value});
}

final class ParityIgnore {
  const ParityIgnore();
}
''';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(WriteMapFixTest);
    defineReflectiveTests(NamedParametersFixTest);
    defineReflectiveTests(PositionalParameterFixTest);
    defineReflectiveTests(ExtensionSuffixFixTest);
    defineReflectiveTests(BooleanRenameFixTest);
    defineReflectiveTests(ParityFixTest);
    defineReflectiveTests(GuardFixTest);
    defineReflectiveTests(UnusedCallbackFixTest);
  });
}

/// `prefer_map_over_collection_for` and its fix on loops whose variable carries a type.
@reflectiveTest
final class WriteMapFixTest extends FixCheckTest {
  @override
  void setUp() {
    rule = PreferMapOverCollectionFor();
    super.setUp();
  }

  Future<void> test_typedLoopVariableOverDynamicStillCompiles() async {
    // Arrange
    const code = '''
final List<dynamic> raw = <dynamic>['a', 'bb'];
final List<int> lengths = [for (final String word in raw) word.length];
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: WriteMap.new);

    // Assert
    expect(errors, isEmpty);
  }

  Future<void> test_typedLoopVariableTornOffStillCompiles() async {
    // Arrange
    const code = '''
int parse(String text) => text.length;

final List<dynamic> raw = <dynamic>['a', 'bb'];
final List<int> lengths = [for (final String word in raw) parse(word)];
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: WriteMap.new);

    // Assert
    expect(errors, isEmpty);
  }

  Future<void> test_typeArgumentOfAPrefixedImportStillCompiles() async {
    // Arrange
    newFile('$testPackageLibPath/shapes.dart', '''
class Shape {
  const Shape();
}

class Circle extends Shape {
  final int radius;

  const Circle(this.radius);
}
''');
    const code = '''
import 'shapes.dart' as shapes;

final List<shapes.Shape> all = [for (final radius in <int>[1, 2]) shapes.Circle(radius)];
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: WriteMap.new);

    // Assert
    expect(errors, isEmpty);
  }
}

/// `named_parameters_from_two` and its fix on names a named parameter cannot take.
@reflectiveTest
final class NamedParametersFixTest extends FixCheckTest {
  @override
  void setUp() {
    rule = NamedParametersFromTwo();
    super.setUp();
  }

  Future<void> test_privateParametersStillCompile() async {
    // Arrange
    const code = '''
int area(int _width, int _height) => _width * _height;

int square() => area(2, 3);
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: WriteParametersNamed.new);

    // Assert
    expect(errors, isEmpty);
  }

  Future<void> test_wildcardParameterStillCompiles() async {
    // Arrange
    const code = '''
int pick(int _, int value) => value;

int picked() => pick(1, 2);
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: WriteParametersNamed.new);

    // Assert
    expect(errors, isEmpty);
  }

  Future<void> test_privateFieldParametersStillCompile() async {
    // Arrange
    const code = '''
final class Size {
  final int _width;
  final int _height;

  const Size(this._width, this._height);

  int get area => _width * _height;
}

const Size unit = Size(1, 1);
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: WriteParametersNamed.new);

    // Assert
    expect(errors, isEmpty);
  }

  Future<void> test_tearOffInAnotherLibraryStillCompiles() async {
    // Arrange
    final other = newFile('$testPackageLibPath/other.dart', '''
import 'test.dart';

final int Function(int, int) combine = add;
''');
    const code = '''
int add(int first, int second) => first + second;
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: WriteParametersNamed.new, path: other.path);

    // Assert
    expect(errors, isEmpty);
  }
}

/// `single_parameter_positional` and its fix on a function torn off in another library.
@reflectiveTest
final class PositionalParameterFixTest extends FixCheckTest {
  @override
  void setUp() {
    rule = SingleParameterPositional();
    super.setUp();
  }

  Future<void> test_tearOffInAnotherLibraryStillCompiles() async {
    // Arrange
    final other = newFile('$testPackageLibPath/other.dart', '''
import 'test.dart';

final String Function({required String name}) hello = greet;
''');
    const code = r'''
String greet({required String name}) => 'Hello $name';
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: WriteParameterPositional.new, path: other.path);

    // Assert
    expect(errors, isEmpty);
  }
}

/// `extension_name_suffix` and its fix on extensions named elsewhere.
@reflectiveTest
final class ExtensionSuffixFixTest extends FixCheckTest {
  @override
  void setUp() {
    rule = ExtensionNameSuffix();
    super.setUp();
  }

  Future<void> test_overrideInAnotherLibraryStillCompiles() async {
    // Arrange
    final other = newFile('$testPackageLibPath/other.dart', '''
import 'test.dart';

int twice(String text) => Strings(text).doubled;
''');
    const code = '''
extension Strings on String {
  int get doubled => length * 2;
}
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: AddExtensionSuffix.new, path: other.path);

    // Assert
    expect(errors, isEmpty);
  }

  Future<void> test_overrideInAPartFileStillCompiles() async {
    // Arrange
    final part = newFile('$testPackageLibPath/part.dart', '''
part of 'test.dart';

int twice(String text) => Strings(text).doubled;
''');
    const code = '''
part 'part.dart';

extension Strings on String {
  int get doubled => length * 2;
}
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: AddExtensionSuffix.new, path: part.path);

    // Assert
    expect(errors, isEmpty);
  }

  Future<void> test_nameAlreadyTakenStillCompiles() async {
    // Arrange
    const code = '''
final class StringsExtension {
  const StringsExtension();
}

extension Strings on String {
  int get doubled => length * 2;
}
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: AddExtensionSuffix.new);

    // Assert
    expect(errors, isEmpty);
  }
}

/// The editor fix of `boolean_name_is` on a name that another declaration already holds.
@reflectiveTest
final class BooleanRenameFixTest extends FixCheckTest {
  @override
  void setUp() {
    rule = BooleanNameIs();
    super.setUp();
  }

  Future<void> test_renamedLocalDoesNotCaptureAField() async {
    // Arrange
    const code = r'''
final class Panel {
  bool isEnabled = false;

  String describe() {
    final enabled = true;
    return '$enabled/${isEnabled}';
  }
}
''';

    // Act
    final text = await fixed(code: code, factory: RenameBoolean.new, isBulk: false);

    // Assert
    expect(text, isNot(contains(r"return '$isEnabled/${isEnabled}';")));
  }

  Future<void> test_renamedFieldDoesNotCollideWithAGetter() async {
    // Arrange
    const code = '''
final class Panel {
  final bool enabled;

  const Panel(this.enabled);

  bool get isEnabled => true;
}
''';
    final text = await fixed(code: code, factory: RenameBoolean.new, isBulk: false);

    // Act
    newFile(testFilePath, text);
    final errors = await errorsIn(testFilePath);

    // Assert
    expect(errors, isEmpty);
  }
}

/// `parity_missing_prop` and its fix with fields the subclass cannot read under their name.
@reflectiveTest
final class ParityFixTest extends FixCheckTest {
  @override
  void setUp() {
    newPackage('fiber_parity').addFile('lib/parity.dart', _parityStub);
    rule = ParityMissingProp();
    super.setUp();
  }

  Future<void> test_privateFieldOfASuperclassInAnotherLibraryStillCompiles() async {
    // Arrange
    newFile('$testPackageLibPath/base.dart', '''
import 'package:fiber_parity/parity.dart';

class Base with Parity {
  final int _secret;

  const Base(this._secret);

  @override
  void props(ParityProps props) => props.value(name: 'secret', value: _secret);
}
''');
    const code = '''
import 'package:fiber_parity/parity.dart';

import 'base.dart';

final class Child extends Base {
  final int size;

  const Child(super.secret, this.size);

  @override
  void props(ParityProps props) => props.value(name: 'size', value: size);
}
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: WriteParityProps.new);

    // Assert
    expect(errors, isEmpty);
  }

  Future<void> test_fieldNamedAsThePropsParameterIsReadFromTheField() async {
    // Arrange
    const code = '''
import 'package:fiber_parity/parity.dart';

final class Tag with Parity {
  final String p;
  final int size;

  const Tag(this.p, this.size);

  @override
  void props(ParityProps p) => p.value(name: 'size', value: size);
}
''';

    // Act
    final text = await fixed(code: code, factory: WriteParityProps.new);

    // Assert
    expect(text, isNot(contains("value(name: 'p', value: p)")));
  }
}

/// The fix of `guard_on_one_line` on a guard with a comment before its block.
@reflectiveTest
final class GuardFixTest extends FixCheckTest {
  @override
  void setUp() {
    rule = GuardOnOneLine();
    super.setUp();
  }

  Future<void> test_commentBeforeTheBlockIsKept() async {
    // Arrange
    const code = '''
int first(List<int> values) {
  if (values.isEmpty) /* nothing to read */ {
    return 0;
  }
  return values.first;
}
''';

    // Act
    final text = await fixed(code: code, factory: WriteGuardOnOneLine.new);

    // Assert
    expect(text, contains('nothing to read'));
  }
}

/// The fix of `unused_callback_parameter` on parameters a wildcard cannot replace.
@reflectiveTest
final class UnusedCallbackFixTest extends FixCheckTest {
  @override
  void setUp() {
    rule = UnusedCallbackParameter();
    super.setUp();
  }

  Future<void> test_optionalParameterWithADefaultStillCompiles() async {
    // Arrange
    const code = '''
int call(int Function([int]) callback) => callback();

int run() => call(([int count = 1]) => 0);
''';

    // Act
    final errors = await errorsAfterFix(code: code, factory: RenameToWildcard.new);

    // Assert
    expect(errors, isEmpty);
  }
}
