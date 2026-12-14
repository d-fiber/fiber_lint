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

import 'dart:io';

import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_lint/fixer.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

Directory _package(Map<String, String> files) {
  final directory = Directory(Directory.systemTemp.createTempSync('fix_command_').resolveSymbolicLinksSync());
  final all = <String, String>{
    'pubspec.yaml': 'name: sample\nenvironment:\n  sdk: ">=3.13.0 <4.0.0"\n',
    'analysis_options.yaml': 'linter:\n  rules:\n    - prefer_const_declarations\n',
    ...files,
  };
  for (final entry in all.entries) {
    File(p.join(directory.path, entry.key))
      ..createSync(recursive: true)
      ..writeAsStringSync(entry.value);
  }
  Process.runSync(Platform.resolvedExecutable, <String>['pub', 'get', '--offline'], workingDirectory: directory.path);
  return directory;
}

void main() {
  final current = Directory.current;
  late Directory directory;

  tearDown(() {
    Directory.current = current;
    directory.deleteSync(recursive: true);
  });

  test('the help is shown without fixing anything', () async {
    // Arrange
    directory = _package(const <String, String>{'lib/main.dart': 'final int answer = 42;\n'});
    Directory.current = directory;

    // Act
    final code = await runFixCommand(arguments: <String>['--help'], lints: commonLints);

    // Assert
    expect(code, 0);
    expect(File(p.join(directory.path, 'lib/main.dart')).readAsStringSync(), 'final int answer = 42;\n');
  });

  test('the package in the current directory is fixed', () async {
    // Arrange
    directory = _package(const <String, String>{
      'lib/main.dart': 'final int answer = 42;\n',
      'lib/other.dart': 'final int question = 6;\nfinal int times = 7;\n',
    });
    Directory.current = directory;

    // Act
    final code = await runFixCommand(arguments: const <String>[], lints: commonLints);

    // Assert
    expect(code, 0);
    expect(File(p.join(directory.path, 'lib/main.dart')).readAsStringSync(), 'const int answer = 42;\n');
  });

  test('a package with nothing to fix is left alone', () async {
    // Arrange
    directory = _package(const <String, String>{'lib/main.dart': 'const int answer = 42;\n'});
    Directory.current = directory;

    // Act
    final code = await runFixCommand(arguments: <String>['lib/main.dart'], lints: commonLints);

    // Assert
    expect(code, 0);
  });

  test('a target that does not exist fails', () async {
    // Arrange
    directory = _package(const <String, String>{});
    Directory.current = directory;

    // Act
    final code = await runFixCommand(arguments: <String>['lib/missing.dart'], lints: commonLints);

    // Assert
    expect(code, 1);
  });
}
