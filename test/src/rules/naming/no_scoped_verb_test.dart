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
import 'package:fiber_lint/src/rules/naming/no_scoped_verb.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoScopedVerbTest);
  });
}

@reflectiveTest
final class NoScopedVerbTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoScopedVerb();
    newPackage('sinks').addFile('lib/sinks.dart', '''
abstract class Lines {
  void writeAll(List<String> lines);
}
''');
    super.setUp();
  }

  Future<void> test_verbThenAllEachOrMany() async {
    // Arrange
    const code = '''
abstract class Downloads {
  void deleteAll();
  void saveEach(List<int> values);
  List<int> getMany(List<int> keys);
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('deleteAll'), 'deleteAll'.length, correctionContains: "'all.delete()'"),
      lint(code.indexOf('saveEach'), 'saveEach'.length),
      lint(code.indexOf('getMany'), 'getMany'.length),
    ]);
  }

  Future<void> test_operationVerbThenBy() async {
    // Arrange
    const code = '''
abstract class Users {
  int? findById(int id);
  void upsertByEmail(String email);
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('findById'), 'findById'.length, correctionContains: "'id(value)', then call 'get()'"),
      lint(code.indexOf('upsertByEmail'), 'upsertByEmail'.length, correctionContains: "'save()'"),
    ]);
  }

  Future<void> test_operationVerbThenPreposition() async {
    // Arrange
    const code = '''
abstract class Jobs {
  int countInState(int state);
  void deleteBefore(DateTime cutoff);
  String? readFromCache(String key);
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('countInState'), 'countInState'.length, correctionContains: "'state(value)'"),
      lint(code.indexOf('deleteBefore'), 'deleteBefore'.length, correctionContains: "'before(value)'"),
      lint(code.indexOf('readFromCache'), 'readFromCache'.length, correctionContains: "'cache(value)'"),
    ]);
  }

  Future<void> test_topLevelAndPrivateFunctions() async {
    // Arrange
    const code = '''
void releaseAll(List<int> releases) {}

void _refreshAll() {}

void run() => _refreshAll();
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('releaseAll'), 'releaseAll'.length),
      lint(code.indexOf('_refreshAll'), '_refreshAll'.length),
    ]);
  }

  Future<void> test_overrideOfAnExternalMemberIsImposed() async {
    // Assert
    await assertNoDiagnostics('''
import 'package:sinks/sinks.dart';

abstract final class Console implements Lines {
  @override
  void writeAll(List<String> lines);
}
''');
  }

  Future<void> test_membersMirroringTheCollectionsOfDartCore() async {
    // Assert
    await assertNoDiagnostics('''
abstract class ObservableList<E> {
  void addAll(List<E> values);
  void insertAll(int index, List<E> values);
  void removeAll(List<E> values);
}

abstract class ObservableMap<K, V> {
  void addAll(Map<K, V> other);
  V putIfAbsent(K key, V Function() ifAbsent);
  void forEach(void Function(K key, V value) action);
}

abstract class ObservableString {
  void replaceAll(String from, String to);
}
''');
  }

  Future<void> test_membersMirroringACollectionOrNull() async {
    // Assert
    await assertNoDiagnostics('''
abstract class ObservableStringOrNull {
  void replaceAll({required Pattern from, required String to});
}

abstract class ObservableListOrNull<E> {
  void addAll(List<E> items);
  void insertAll({required int index, required List<E> items});
}

abstract class PreferenceMapNullable<K, V> {
  void addAll(Map<K, V> entries);
}
''');
  }

  Future<void> test_mirrorNameOnANullableHolderOfNoCollectionIsReported() async {
    // Arrange
    const code = '''
abstract class ObservableIntOrNull {
  void replaceAll(int from, int to);
}

abstract class TasksOrNull {
  void addAll(List<int> tasks);
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('replaceAll'), 'replaceAll'.length),
      lint(code.indexOf('addAll'), 'addAll'.length),
    ]);
  }

  Future<void> test_mirrorNameOutOfACollectionIsReported() async {
    // Arrange
    const code = '''
abstract class Downloads {
  void removeAll();
}
''';

    // Assert
    await assertDiagnostics(code, [lint(code.indexOf('removeAll'), 'removeAll'.length)]);
  }

  Future<void> test_wordsOfAQueryLanguage() async {
    // Assert
    await assertNoDiagnostics('''
abstract class Query {
  Query groupBy(String column);
  Query orderBy(String column);
  Query orderByKey();
  Query orderByValue();
  Query sortedByDescending(String column);
  Query groupByTime(Duration bucket);
  bool hasAll(List<String> values);
}
''');
  }

  Future<void> test_testsOfTestReflectiveLoader() async {
    // Assert
    await assertNoDiagnostics('''
final class DaoTest {
  void test_deleteAll() {}
  void test_findById() {}
}
''');
  }

  Future<void> test_gettersAndFieldsAreNouns() async {
    // Assert
    await assertNoDiagnostics('''
abstract class Router {
  Map<String, int> get routesByPath;
  final Map<String, int> buildsByLabel = <String, int>{};
}
''');
  }

  Future<void> test_plainVerbs() async {
    // Assert
    await assertNoDiagnostics('''
abstract class Tasks {
  void delete(List<int> keys);
  void refresh();
  int? find(int id);
}
''');
  }

  Future<void> test_generatedFileIsLeftAlone() async {
    // Arrange
    final file = newFile('$testPackageLibPath/tasks.g.dart', 'void deleteAll() {}\n');

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }
}
