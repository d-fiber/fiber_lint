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
    FileFix(code: 'prefer_arrow_body', edits: <SourceEdit>[SourceEdit(offset, length, '#')]);

void main() {
  test('fixes that do not touch are all kept', () {
    // Arrange
    final fixes = <FileFix>[_fix(offset: 10, length: 5), _fix(offset: 0, length: 5)];

    // Act
    final kept = FileFix.separate(fixes);

    // Assert
    expect(kept.map((fix) => fix.start), <int>[0, 10]);
  });

  test('a fix inside another one waits for the next pass', () {
    // Arrange
    final fixes = <FileFix>[_fix(offset: 0, length: 20), _fix(offset: 5, length: 5)];

    // Act
    final kept = FileFix.separate(fixes);

    // Assert
    expect(kept.map((fix) => fix.start), <int>[0]);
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
    final same = FileFix(code: 'prefer_arrow_body', edits: <SourceEdit>[SourceEdit(1, 2, 'bc')]);
    final other = FileFix(code: 'prefer_arrow_body', edits: <SourceEdit>[SourceEdit(1, 2, 'xy')]);

    // Act
    final changes = <bool>[same.changes('abcd'), other.changes('abcd')];

    // Assert
    expect(changes, <bool>[false, true]);
  });
}
