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

import 'package:fiber_lint/src/analysis/names/boolean_name.dart';
import 'package:test/test.dart';

void main() {
  group('BooleanName', () {
    test('takes is and a capital, in the affirmative, private or not', () {
      // Arrange
      const names = <String>[
        'isEnabled',
        '_isEnabled',
        'isA11y',
        'isUnique',
        'isNotified',
        'isNone',
        'isUndo',
        'isNotEmpty',
        'is2faEnabled',
      ];

      // Act
      final misnamed = names.where((name) => !BooleanName(name).isWellNamed);

      // Assert
      expect(misnamed, isEmpty);
    });

    test('suggests no name for a modal, which is renamed by hand', () {
      // Arrange
      const names = <String>['canRetry', '_hasError', 'shouldSync', 'will', 'canvasShown', 'hasty'];

      // Act
      final renamed = names.map((name) => BooleanName(name).renamed);

      // Assert
      expect(renamed, <String?>[null, null, null, null, 'isCanvasShown', 'isHasty']);
    });

    test('puts is first in a name without it', () {
      // Arrange
      const names = <String>['enabled', '_loading', 'isolated', 'is', 'isEnabled'];

      // Act
      final renamed = names.map((name) => BooleanName(name).renamed);

      // Assert
      expect(renamed, <String?>['isEnabled', '_isLoading', 'isIsolated', 'isIs', null]);
    });

    test('finds the negative names and their affirmative', () {
      // Arrange
      const names = <String>[
        'isNotReady',
        '_isNonNull',
        'isDisabled',
        'disabledByUser',
        'notReady',
        'isNoNetwork',
        'isNot',
      ];

      // Act
      final read = names.map(BooleanName.new).toList();

      // Assert
      expect(read.every((name) => name.isNegative && !name.isWellNamed && name.renamed == null), isTrue);
      expect(read.map((name) => name.suggestion), <String?>[
        'isReady',
        '_isNull',
        'isEnabled',
        'isEnabledByUser',
        'isReady',
        null,
        null,
      ]);
    });

    test('reads the words of a domain as affirmative, not as a negation', () {
      // Arrange
      const names = <String>['isUnread', 'isUndo', 'isUnit', 'isUnique', 'isUniversal', '_isUnreadShown', 'unread'];

      // Act
      final read = names.map(BooleanName.new).toList();

      // Assert
      expect(read.map((name) => name.isNegative), everyElement(isFalse));
      expect(read.map((name) => name.isWellNamed), <bool>[true, true, true, true, true, true, false]);
      expect(read.last.suggestion, 'isUnread');
    });

    test('still finds the negations that start with un', () {
      // Arrange
      const names = <String>['isUnknown', 'isUnsaved', 'unavailable'];

      // Act
      final read = names.map(BooleanName.new).toList();

      // Assert
      expect(read.map((name) => name.isNegative), everyElement(isTrue));
      expect(read.map((name) => name.suggestion), <String?>['isKnown', 'isSaved', 'isAvailable']);
    });

    test('suggests no name for a name with a dollar or an underscore inside', () {
      // Arrange
      const names = <String>['is_enabled', r'is$enabled', r'$enabled', 'enabled_now'];

      // Act
      final renamed = names.map((name) => BooleanName(name).renamed);

      // Assert
      expect(renamed, everyElement(isNull));
    });
  });
}
