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

/// The part of `package:fiber_parity/parity.dart` the rules read, as
/// fiber_parity 3 writes it.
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

/// [_parityStub] as fiber_parity 2 writes it, whose `value` takes the name
/// and the value in order.
final String _parity2Stub = _parityStub.replaceFirst(
  'void value({required String name, required Object? value});',
  'void value(String name, Object? value);',
);

/// A test of a rule about `Parity` classes, with fiber_parity stubbed.
///
/// A subclass sets `rule` in `setUp` before calling it, and writes its code
/// with [code], which imports the package:
///
/// ```dart
/// await assertNoDiagnostics(code('final class Idle with Parity {}'));
/// ```
abstract base class ParityRuleTest extends AnalysisRuleTest {
  /// Whether the stub is the one of fiber_parity 2 rather than 3.
  bool get isOnParity2 => false;

  @override
  void setUp() {
    newPackage('fiber_parity').addFile('lib/parity.dart', isOnParity2 ? _parity2Stub : _parityStub);
    super.setUp();
  }

  /// [body] after the import of fiber_parity.
  String code(String body) => "import 'package:fiber_parity/parity.dart';\n\n$body";
}
