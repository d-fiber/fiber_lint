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
import 'package:fiber_lint/src/rules/naming/no_open_word.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoOpenWordTest);
  });
}

@reflectiveTest
final class NoOpenWordTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoOpenWord();
    newPackage('fiber_observable').addFile('lib/fiber_observable.dart', '''
abstract class Observable<T> {
  T get value;
}
''');
    newPackage('channels').addFile('lib/channels.dart', '''
abstract class Channel {
  Future<void> open();
  bool get isOpen;
}
''');
    newPackage('json').addFile('lib/json.dart', '''
final class Json {
  const Json();
}
''');
    newPackage('pigeon').addFile('lib/pigeon.dart', 'const int pigeon = 1;\n');
    super.setUp();
  }

  Future<void> test_staticMethodThatBuildsItsClass() async {
    // Arrange
    const code = '''
final class PreferencesDao {
  PreferencesDao._();

  static Future<PreferencesDao> open() async => PreferencesDao._();
  static PreferencesDao openInMemory() => PreferencesDao._();
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(
        code.indexOf('open()'),
        'open'.length,
        messageContainsAll: <String>["'open' names the setup of 'PreferencesDao' with 'open'"],
        correctionContains: "call 'initialize()'",
      ),
      lint(code.indexOf('openInMemory'), 'openInMemory'.length),
    ]);
  }

  Future<void> test_topLevelFunctionThatBuildsAClassWithATeardown() async {
    // Arrange
    const code = '''
final class MediaEntries {
  void dispose() {}
}

Future<MediaEntries> openMediaCache() async => MediaEntries();
''';

    // Assert
    await assertDiagnostics(code, [
      lint(
        code.indexOf('openMediaCache'),
        'openMediaCache'.length,
        messageContainsAll: <String>["names the setup of 'MediaEntries'"],
      ),
    ]);
  }

  Future<void> test_methodNextToInitialize() async {
    // Arrange
    const code = '''
abstract class Valkey {
  Future<void> initialize(String url);
  Future<void> openConnection();
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('openConnection'), 'openConnection'.length, correctionContains: "in 'initialize()'"),
    ]);
  }

  Future<void> test_flagOfTheSetupOnAClassWithInitialize() async {
    // Arrange
    const code = '''
import 'package:fiber_observable/fiber_observable.dart';

abstract class AuthCapability {
  bool isOpened = false;

  Future<void> initialize();
  Observable<bool> get isOpen;
}
''';

    // Assert
    await assertDiagnostics(code, [
      lint(code.indexOf('isOpened'), 'isOpened'.length, correctionContains: "'Observable<bool> isInitialized'"),
      lint(code.indexOf('isOpen;'), 'isOpen'.length),
    ]);
  }

  Future<void> test_routeNavigationOpenStaysSilent() async {
    // Assert
    await assertNoDiagnostics('''
abstract class RouteNavigation {
  void open(String location);
}
''');
  }

  Future<void> test_openSettingsStaysSilent() async {
    // Assert
    await assertNoDiagnostics('''
abstract final class Permissions {
  static Future<bool> openSettings() async => true;
}
''');
  }

  Future<void> test_openReadAndOpenWriteStaySilent() async {
    // Assert
    await assertNoDiagnostics('''
final class UploadedFile {
  Future<void> initialize() async {}

  Stream<List<int>> openRead() => Stream<List<int>>.value(<int>[]);

  UploadedFile openWrite() => this;
}
''');
  }

  Future<void> test_otherSensesOfOpenStaySilent() async {
    // Assert
    await assertNoDiagnostics('''
final class Session {
  void close() {}
}

abstract class Sessions {
  Session open();
}

final class Panel {
  bool isOpen = false;

  void toggle() => isOpen = !isOpen;
}

int openTasks(List<int> tasks) => tasks.length;
''');
  }

  Future<void> test_openIdIsAProperNoun() async {
    // Assert
    await assertNoDiagnostics('''
final class OpenIdProvider {
  OpenIdProvider._();

  static OpenIdProvider openId() => OpenIdProvider._();
}
''');
  }

  Future<void> test_overrideOfAnExternalMemberIsImposed() async {
    // Assert
    await assertNoDiagnostics('''
import 'package:channels/channels.dart';

abstract class Socket implements Channel {
  Future<void> initialize();

  @override
  Future<void> open();

  @override
  bool get isOpen;
}
''');
  }

  Future<void> test_fieldOfAJsonModel() async {
    // Assert
    await assertNoDiagnostics('''
import 'package:json/json.dart';

@Json()
final class Door {
  final bool isOpen;

  const Door({required this.isOpen});

  static Future<void> initialize() async {}
}
''');
  }

  Future<void> test_pigeonInputIsLeftAlone() async {
    // Assert
    await assertNoDiagnostics('''
import 'package:pigeon/pigeon.dart';

final class CameraHostApi {
  static CameraHostApi open() => CameraHostApi();
}

const int version = pigeon;
''');
  }

  Future<void> test_generatedFileIsLeftAlone() async {
    // Arrange
    final file = newFile(
      '$testPackageLibPath/tables.g.dart',
      'final class Tables {\n  static Tables open() => Tables();\n}\n',
    );

    // Assert
    await assertNoDiagnosticsInFile(file.path);
  }
}
