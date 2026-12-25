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

import 'package:fiber_lint/src/fixer/reported_diagnostic.dart';
import 'package:test/test.dart';

void main() {
  test('an entry of dart analyze is read', () {
    // Arrange
    const json = <String, Object?>{
      'code': 'prefer_arrow_body',
      'location': <String, Object?>{
        'file': '/project/app/lib/main.dart',
        'range': <String, Object?>{
          'start': <String, Object?>{'offset': 30},
          'end': <String, Object?>{'offset': 43},
        },
      },
    };

    // Act
    final diagnostic = ReportedDiagnostic.fromJson(json);

    // Assert
    expect(diagnostic?.code, 'prefer_arrow_body');
    expect(diagnostic?.path, '/project/app/lib/main.dart');
    expect(diagnostic?.offset, 30);
    expect(diagnostic?.length, 13);
    expect(diagnostic?.isError, isFalse);
  });

  test('a compile error of dart analyze is told apart', () {
    // Arrange
    const json = <String, Object?>{
      'code': 'undefined_identifier',
      'severity': 'ERROR',
      'location': <String, Object?>{
        'file': '/project/app/lib/main.dart',
        'range': <String, Object?>{
          'start': <String, Object?>{'offset': 30},
          'end': <String, Object?>{'offset': 43},
        },
      },
    };

    // Act
    final diagnostic = ReportedDiagnostic.fromJson(json);

    // Assert
    expect(diagnostic?.isError, isTrue);
  });

  test('an entry of another shape is skipped', () {
    // Act
    final diagnostic = ReportedDiagnostic.fromJson(<String, Object?>{'code': 'prefer_arrow_body'});

    // Assert
    expect(diagnostic, isNull);
  });
}
