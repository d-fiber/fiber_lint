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

import 'dart:convert';
import 'dart:io';

import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_lint/fixer.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../support/final_locals.dart';

const String _constOptions = 'linter:\n  rules:\n    - prefer_const_declarations\n';
const String _finalOptions = 'linter:\n  rules:\n    - prefer_final_locals\n';
const String _notConst = 'final origin = 0;\n';
const String _notFinal = 'int twice(int value) {\n  var result = value * 2;\n  return result;\n}\n';

/// Writes a package named [name] in [parent] with [files], its dependencies got.
Directory _package({required Directory parent, required String name, required Map<String, List<int>> files}) {
  final directory = Directory(p.join(parent.path, name))..createSync(recursive: true);
  final all = <String, List<int>>{
    'pubspec.yaml': utf8.encode('name: $name\nenvironment:\n  sdk: ">=3.13.0 <4.0.0"\n'),
    ...files,
  };
  for (final entry in all.entries) {
    File(p.join(directory.path, entry.key))
      ..createSync(recursive: true)
      ..writeAsBytesSync(entry.value);
  }
  Process.runSync(Platform.resolvedExecutable, <String>['pub', 'get', '--offline'], workingDirectory: directory.path);
  return directory;
}

/// A [CommonLintsException] of [code].
Matcher _failure(CommonLintsErrorCode code) =>
    isA<CommonLintsException>().having((failure) => failure.code, 'code', code);

List<Lint> get _finalLocals => <Lint>[
  Lint(rule: FinalLocals(), fixes: <FixFactory>[MakeFinal.new]),
];

void main() {
  late Directory root;

  setUp(() => root = Directory(Directory.systemTemp.createTempSync('audit_fixer_').resolveSymbolicLinksSync()));

  tearDown(() => root.deleteSync(recursive: true));

  test('a target above the package never fixes the packages next to it', () async {
    // Arrange
    final app = _package(
      parent: root,
      name: 'app',
      files: <String, List<int>>{
        'analysis_options.yaml': utf8.encode(_constOptions),
        'lib/main.dart': utf8.encode(_notConst),
      },
    );
    final sibling = _package(
      parent: root,
      name: 'sibling',
      files: <String, List<int>>{
        'analysis_options.yaml': utf8.encode(_constOptions),
        'lib/main.dart': utf8.encode(_notConst),
      },
    );

    // Act
    final fix = LintFixer(directory: app, lints: const <Lint>[]).fix(<String>['..']);

    // Assert
    await expectLater(fix, throwsA(_failure(CommonLintsErrorCode.targetOutsidePackage)));
    expect(File(p.join(sibling.path, 'lib/main.dart')).readAsStringSync(), _notConst);
  });

  test('an absolute target out of the package never fixes it', () async {
    // Arrange
    final app = _package(
      parent: root,
      name: 'app',
      files: <String, List<int>>{
        'analysis_options.yaml': utf8.encode(_constOptions),
        'lib/main.dart': utf8.encode(_notConst),
      },
    );
    final outside = _package(
      parent: root,
      name: 'outside',
      files: <String, List<int>>{
        'analysis_options.yaml': utf8.encode(_constOptions),
        'lib/main.dart': utf8.encode(_notConst),
      },
    );

    // Act
    final fix = LintFixer(directory: app, lints: const <Lint>[]).fix(<String>[root.path]);

    // Assert
    await expectLater(fix, throwsA(_failure(CommonLintsErrorCode.targetOutsidePackage)));
    expect(File(p.join(outside.path, 'lib/main.dart')).readAsStringSync(), _notConst);
  });

  test('a file that is not UTF-8 fails with an exit code, not a crash', () async {
    // Arrange
    final latin1Comment = <int>[...utf8.encode('// caf'), 0xE9, ...utf8.encode('\n')];
    final app = _package(
      parent: root,
      name: 'app',
      files: <String, List<int>>{
        'analysis_options.yaml': utf8.encode(_finalOptions),
        'lib/main.dart': <int>[...latin1Comment, ...utf8.encode(_notFinal)],
      },
    );
    final current = Directory.current;
    Directory.current = app;
    addTearDown(() => Directory.current = current);

    // Act
    final run = runFixCommand(arguments: const <String>[], lints: _finalLocals);

    // Assert
    await expectLater(run, completion(isA<int>()));
  });

  test('a file that starts with a byte order mark is fixed at the right place', () async {
    // Arrange
    final app = _package(
      parent: root,
      name: 'app',
      files: <String, List<int>>{
        'analysis_options.yaml': utf8.encode(_finalOptions),
        'lib/main.dart': <int>[0xEF, 0xBB, 0xBF, ...utf8.encode(_notFinal)],
      },
    );

    // Act
    await LintFixer(directory: app, lints: _finalLocals).fix();

    // Assert
    final text = utf8.decode(File(p.join(app.path, 'lib/main.dart')).readAsBytesSync()).replaceFirst('\uFEFF', '');
    expect(text, _notFinal.replaceFirst('var', 'final'));
  });

  test('a file linked from out of the package is never written', () async {
    // Arrange
    final outside = Directory(p.join(root.path, 'outside'))..createSync();
    final real = File(p.join(outside.path, 'shared.dart'))..writeAsStringSync(_notFinal);
    final app = _package(
      parent: root,
      name: 'app',
      files: <String, List<int>>{'analysis_options.yaml': utf8.encode(_finalOptions)},
    );
    Directory(p.join(app.path, 'lib')).createSync();
    Link(p.join(app.path, 'lib/shared.dart')).createSync(real.path);

    // Act
    await LintFixer(directory: app, lints: _finalLocals).fix();

    // Assert
    expect(real.readAsStringSync(), _notFinal);
  });

  test('a second run finds nothing left to fix', () async {
    // Arrange
    final app = _package(
      parent: root,
      name: 'app',
      files: <String, List<int>>{
        'analysis_options.yaml': utf8.encode(
          'linter:\n  rules:\n    - prefer_final_locals\n    - prefer_const_declarations\n',
        ),
        'lib/main.dart': utf8.encode('$_notConst$_notFinal'),
      },
    );
    await LintFixer(directory: app, lints: _finalLocals).fix();

    // Act
    final report = await LintFixer(directory: app, lints: _finalLocals).fix();

    // Assert
    expect(report.fixes, isEmpty);
  });

  test('a file that cannot be written fails with an exit code, not a crash', () async {
    // Arrange
    final app = _package(
      parent: root,
      name: 'app',
      files: <String, List<int>>{
        'analysis_options.yaml': utf8.encode(_finalOptions),
        'lib/main.dart': utf8.encode(_notFinal),
      },
    );
    final main = p.join(app.path, 'lib/main.dart');
    Process.runSync('chmod', <String>['444', main]);
    addTearDown(() => Process.runSync('chmod', <String>['644', main]));
    final current = Directory.current;
    Directory.current = app;
    addTearDown(() => Directory.current = current);

    // Act
    final run = runFixCommand(arguments: const <String>[], lints: _finalLocals);

    // Assert
    await expectLater(run, completion(1));
    expect(File(main).readAsStringSync(), _notFinal);
  });

  test('a pass whose fixes break the code is put back', () async {
    // Arrange
    final app = _package(
      parent: root,
      name: 'app',
      files: <String, List<int>>{
        'analysis_options.yaml': utf8.encode(_finalOptions),
        'lib/main.dart': utf8.encode(_notFinal),
      },
    );
    final lints = <Lint>[
      Lint(rule: FinalLocals(), fixes: <FixFactory>[WriteBrokenCode.new]),
    ];

    // Act
    final fix = LintFixer(directory: app, lints: lints).fix();

    // Assert
    await expectLater(fix, throwsA(_failure(CommonLintsErrorCode.fixBrokeCode)));
    expect(File(p.join(app.path, 'lib/main.dart')).readAsStringSync(), _notFinal);
  });

  test('a single file given as target is fixed', () async {
    // Arrange
    final app = _package(
      parent: root,
      name: 'app',
      files: <String, List<int>>{
        'analysis_options.yaml': utf8.encode(_finalOptions),
        'lib/main.dart': utf8.encode(_notFinal),
        'lib/other.dart': utf8.encode(_notFinal),
      },
    );

    // Act
    await LintFixer(directory: app, lints: _finalLocals).fix(<String>['lib/main.dart']);

    // Assert
    expect(File(p.join(app.path, 'lib/main.dart')).readAsStringSync(), _notFinal.replaceFirst('var', 'final'));
    expect(File(p.join(app.path, 'lib/other.dart')).readAsStringSync(), _notFinal);
  });

  test('a failure of dart format is reported', () async {
    // Arrange
    final app = _package(
      parent: root,
      name: 'app',
      files: <String, List<int>>{
        'analysis_options.yaml': utf8.encode(_finalOptions),
        'lib/main.dart': utf8.encode('${_notFinal}int broken( {\n'),
      },
    );

    // Act
    final report = await LintFixer(directory: app, lints: _finalLocals).fix();

    // Assert
    expect(report.formatFailure, isNotNull);
  });

  test('a run that formats the files reports no failure', () async {
    // Arrange
    final app = _package(
      parent: root,
      name: 'app',
      files: <String, List<int>>{
        'analysis_options.yaml': utf8.encode(_finalOptions),
        'lib/main.dart': utf8.encode(_notFinal),
      },
    );

    // Act
    final report = await LintFixer(directory: app, lints: _finalLocals).fix();

    // Assert
    expect(report.formatFailure, isNull);
  });
}
