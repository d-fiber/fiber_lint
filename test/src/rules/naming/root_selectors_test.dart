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
import 'package:fiber_lint/src/rules/naming/root_selectors.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(RootSelectorsTest);
  });
}

@reflectiveTest
final class RootSelectorsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RootSelectors();
    newPackage('sinks').addFile('lib/sinks.dart', '''
abstract class Closable {
  void close();
}

abstract class Source {
  int? find(int id);
}
''');
    super.setUp();
  }

  Future<void> test_lookupByKey() async {
    // Arrange
    const code = '''
abstract class JobsDao {
  int? find(int id);
  int? findByUrl(Uri url);
  int? lookup(String name);
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(
        code.indexOf('find('),
        'find'.length,
        messageContainsAll: <String>["'find' on 'JobsDao' reads one entry by its key"],
        correctionContains: "'key(id).get()'",
      ),
      lint(code.indexOf('findByUrl'), 'findByUrl'.length),
      lint(code.indexOf('lookup'), 'lookup'.length),
    ]);
  }

  Future<void> test_operationWithTheSelectionInItsName() async {
    // Arrange
    const code = '''
abstract class LogStore {
  void deleteRun(int run);
  int countErrors();
  void upsertEntry(String entry);
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('deleteRun'), 'deleteRun'.length, correctionContains: "'key(id).delete()'"),
      lint(code.indexOf('countErrors'), 'countErrors'.length),
      lint(code.indexOf('upsertEntry'), 'upsertEntry'.length, correctionContains: "'save()'"),
    ]);
  }

  Future<void> test_streamOfAState() async {
    // Arrange
    const code = '''
abstract class PreferencesStore {
  Stream<String> watchTheme();
  Stream<String> get themeStream;
  Stream<String> themeChanges();
  Stream<int> onCountChanged();
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('watchTheme'), 'watchTheme'.length, correctionContains: "'all.stream()'"),
      lint(code.indexOf('themeStream'), 'themeStream'.length),
      lint(code.indexOf('themeChanges'), 'themeChanges'.length),
      lint(code.indexOf('onCountChanged'), 'onCountChanged'.length),
    ]);
  }

  Future<void> test_selectionIsARoot() async {
    // Arrange
    const code = '''
abstract class Selection {}

abstract class TaskAtKey extends Selection {
  int? getValue();
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('getValue'), 'getValue'.length)]);
  }

  Future<void> test_closeOnAClassWithInitialize() async {
    // Arrange
    const code = '''
abstract class Mailer {
  Future<void> initialize();
  void close();
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(
        code.indexOf('close'),
        'close'.length,
        messageContainsAll: <String>["tears down what 'initialize' set up"],
        correctionContains: "'dispose'",
      ),
    ]);
  }

  Future<void> test_domainCommandWithTwoNamedParameters() async {
    // Assert
    await assertNoDiagnostics('''
abstract class VisitDao {
  void saveScroll({required int visitId, required double scrollable});
  void setProgress({required int id, required double progress});
}
''');
  }

  Future<void> test_pluralStreamOfEvents() async {
    // Assert
    await assertNoDiagnostics('''
abstract class DocumentStore {
  Stream<void> get changes;
  Stream<void> folderChanges();
  Stream<String> get events;
  Stream<String> stream();
}
''');
  }

  Future<void> test_selectorsAndOperations() async {
    // Assert
    await assertNoDiagnostics('''
abstract class TasksDao {
  List<int> get all;
  int? key(int id);
  void save(int task);
  void update(int task);
  int insert(int draft);
}
''');
  }

  Future<void> test_classThatIsNoRoot() async {
    // Assert
    await assertNoDiagnostics('''
abstract class Tasks {
  int? find(int id);
  void deleteRun(int run);
  void close();
}
''');
  }

  Future<void> test_overridesAndStaticMembers() async {
    // Assert
    await assertNoDiagnostics('''
import 'package:sinks/sinks.dart';

abstract class MediaCache implements Closable, Source {
  Future<void> initialize();

  @override
  int? find(int id);

  @override
  void close();

  static int? findDefault() => null;
}
''');
  }

  Future<void> test_generatedFileIsLeftAlone() async {
    // Arrange
    final file = newFile('$testPackageLibPath/tasks.g.dart', 'abstract class TasksDao {\n  int? find(int id);\n}\n');

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }
}
