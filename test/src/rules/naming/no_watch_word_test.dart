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
import 'package:fiber_lint/src/rules/naming/no_watch_word.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoWatchWordTest);
  });
}

@reflectiveTest
final class NoWatchWordTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoWatchWord();
    newPackage('watcher').addFile('lib/watcher.dart', '''
abstract class Watchable {
  Stream<int> watch();
}

final class ProcessSignal {
  static const ProcessSignal sigint = ProcessSignal._();

  const ProcessSignal._();

  Stream<ProcessSignal> watch() => Stream<ProcessSignal>.empty();
}

final class DirectoryWatcher {
  DirectoryWatcher(String path);

  Stream<int> get events => Stream<int>.empty();
}
''');
    newPackage('pigeon').addFile('lib/pigeon.dart', 'const int pigeon = 1;\n');
    super.setUp();
  }

  Future<void> test_methodGivingAStreamIsNamedStream() async {
    // Arrange
    const code = '''
abstract class Tasks {
  Stream<List<int>> watchAll();
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('watchAll'), 'watchAll'.length, correctionContains: "Name it 'stream'"),
    ]);
  }

  Future<void> test_callbackSubscriptionIsNamedFollow() async {
    // Arrange
    const code = '''
abstract class Daemon {
  void watch({required void Function() onChange});
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('watch('), 'watch'.length, correctionContains: "'follow'")]);
  }

  Future<void> test_stopwatchFieldIsNamedStopwatch() async {
    // Arrange
    const code = '''
final class RequestTimer {
  final Stopwatch watch = Stopwatch();
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('watch ='), 'watch'.length, correctionContains: "Name it 'stopwatch'"),
    ]);
  }

  Future<void> test_durationIsNamedAfterThePoll() async {
    // Arrange
    const code = '''
const Duration watchPeriod = Duration(seconds: 1);
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('watchPeriod'), 'watchPeriod'.length, correctionContains: 'after the poll'),
    ]);
  }

  Future<void> test_typesAndTheirMembers() async {
    // Arrange
    const code = '''
final class ResourceWatcher {
  ResourceWatcher.watching();
}

mixin Watchable {}

enum Mode { watched }

extension WatchersExtension on int {}

typedef OnWatch = void Function();
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('ResourceWatcher'), 'ResourceWatcher'.length),
      lint(code.indexOf('watching'), 'watching'.length),
      lint(code.indexOf('Watchable'), 'Watchable'.length),
      lint(code.indexOf('watched'), 'watched'.length),
      lint(code.indexOf('WatchersExtension'), 'WatchersExtension'.length),
      lint(code.indexOf('OnWatch'), 'OnWatch'.length),
    ]);
  }

  Future<void> test_parametersAndLocals() async {
    // Arrange
    const code = '''
int count(List<int> watches) {
  final watcher = watches.length;
  for (final watchedValue in watches) {
    if (watchedValue > watcher) return watchedValue;
  }
  return watcher;
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('watches'), 'watches'.length),
      lint(code.indexOf('watcher'), 'watcher'.length),
      lint(code.indexOf('watchedValue'), 'watchedValue'.length),
    ]);
  }

  Future<void> test_privateName() async {
    // Arrange
    const code = '''
final class Analytics {
  int _watchCount = 0;

  int get count => _watchCount++;
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('_watchCount'), '_watchCount'.length)]);
  }

  Future<void> test_stopwatchSwatchColorSwatchAndCloudWatchAreOtherWords() async {
    // Assert
    await assertNoDiagnostics('''
final class ColorSwatch {
  final Stopwatch stopwatch = Stopwatch();
  final int swatch = 0;
}

const String cloudWatchRegion = 'eu-west-1';

final class CloudWatch {}
''');
  }

  Future<void> test_overrideOfAnExternalMemberIsImposed() async {
    // Assert
    await assertNoDiagnostics('''
import 'package:watcher/watcher.dart';

abstract final class Files implements Watchable {
  @override
  Stream<int> watch();
}
''');
  }

  Future<void> test_usesAreNotReported() async {
    // Assert
    await assertNoDiagnostics('''
import 'package:watcher/watcher.dart';

Stream<ProcessSignal> signals() => ProcessSignal.sigint.watch();

Stream<int> folderEvents(String path) => DirectoryWatcher(path).events;
''');
  }

  Future<void> test_stringsAndCommentsAreNotRead() async {
    // Assert
    await assertNoDiagnostics('''
// Runs `fiber watch`.
const String command = 'watch';
''');
  }

  Future<void> test_pigeonInputIsLeftAlone() async {
    // Assert
    await assertNoDiagnostics('''
import 'package:pigeon/pigeon.dart';

abstract class WatchHostApi {
  void watch(bool isWatched);
}

const int version = pigeon;
''');
  }

  Future<void> test_generatedFileIsRead() async {
    // Arrange
    const code = 'Stream<int> watchOf(int id) => Stream<int>.value(id);\n';
    final file = newFile('$testPackageLibPath/tasks.g.dart', code);

    // Assert
    await assertDiagnosticsInFile(file.path, [lint(code.indexOf('watchOf'), 'watchOf'.length)]);
  }
}
