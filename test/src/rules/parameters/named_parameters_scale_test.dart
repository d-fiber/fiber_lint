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

@Tags(<String>['slow'])
library;

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:fiber_lint/src/rules/parameters/named_parameters_from_two.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NamedParametersScaleTest);
  });
}

/// A library of [count] functions that take one parameter, so the rule has nothing to report, each calling the
/// one before it.
String _library(int count) => <String>[
  'int value0(int input) => input;',
  for (var index = 1; index < count; index++) 'int value$index(int input) => value${index - 1}(input) + input;',
].join('\n');

/// `named_parameters_from_two` on a huge library: its time grows with the size of the library, not with its square.
@reflectiveTest
final class NamedParametersScaleTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NamedParametersFromTwo();
    super.setUp();
  }

  /// The milliseconds the analysis of a library of [count] functions takes.
  Future<int> _millisecondsFor(int count) async {
    final file = newFile('$testPackageLibPath/library_$count.dart', _library(count));
    final stopwatch = Stopwatch()..start();
    await resolveFile(file.path);
    return stopwatch.elapsedMilliseconds;
  }

  Future<void> test_fourTimesTheFunctionsTakeAboutFourTimesTheTime() async {
    // Arrange
    await _millisecondsFor(500);
    final small = await _millisecondsFor(1000);

    // Act
    final large = await _millisecondsFor(4000);

    // Assert
    expect(large, lessThan(small * 10), reason: '1000 functions: $small ms, 4000 functions: $large ms');
  }
}
