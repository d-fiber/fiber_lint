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
import 'package:fiber_lint/src/fixer/package_fix.dart';
import 'package:test/test.dart';

FileFix _file({required String path, required int offset, required int length}) =>
    FileFix(code: 'single_parameter_positional', path: path, edits: <SourceEdit>[SourceEdit(offset, length, '#')]);

PackageFix _fix({required int offset, required int length}) =>
    PackageFix(<FileFix>[_file(path: '/a.dart', offset: offset, length: length)]);

void main() {
  test('fixes that do not touch are all kept', () {
    // Arrange
    final fixes = <PackageFix>[_fix(offset: 10, length: 5), _fix(offset: 0, length: 5)];

    // Act
    final kept = PackageFix.separate(fixes);

    // Assert
    expect(kept.map((fix) => fix.files.first.start), <int>[0, 10]);
  });

  test('a fix inside another one waits for the next pass', () {
    // Arrange
    final fixes = <PackageFix>[_fix(offset: 0, length: 20), _fix(offset: 5, length: 5)];

    // Act
    final kept = PackageFix.separate(fixes);

    // Assert
    expect(kept.map((fix) => fix.files.first.start), <int>[0]);
  });

  test('a fix whose edits in another file touch a kept one waits', () {
    // Arrange
    final first = PackageFix(<FileFix>[
      _file(path: '/a.dart', offset: 0, length: 5),
      _file(path: '/b.dart', offset: 10, length: 5),
    ]);
    final second = PackageFix(<FileFix>[
      _file(path: '/c.dart', offset: 0, length: 5),
      _file(path: '/b.dart', offset: 12, length: 1),
    ]);
    final third = PackageFix(<FileFix>[
      _file(path: '/d.dart', offset: 0, length: 5),
      _file(path: '/b.dart', offset: 30, length: 1),
    ]);

    // Act
    final kept = PackageFix.separate(<PackageFix>[third, second, first]);

    // Assert
    expect(kept.map((fix) => fix.path), <String>['/a.dart', '/d.dart']);
  });
}
