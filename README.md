# fiber_lint

[![pub package](https://img.shields.io/pub/v/fiber_lint.svg)](https://pub.dev/packages/fiber_lint)
[![CI](https://github.com/d-fiber/fiber_lint/actions/workflows/ci.yml/badge.svg)](https://github.com/d-fiber/fiber_lint/actions/workflows/ci.yml)

The default lint rules of Fiber projects.

A package turns its analyzer plugin on to get the rules, or a plugin of its own registers them, with their quick fixes, next to its own rules. Its fix command applies those quick fixes to a whole package. The package is pure Dart, as the analysis server needs to compile a plugin.

## Installation

```sh
dart pub add fiber_lint
```

## Usage

### As the plugin of a package

Turn the plugin on in the `analysis_options.yaml` of the package:

```yaml
plugins:
  fiber_lint: ^1.0.1
```

After the first `pub get`, restart the analysis server once so it loads the plugin. Then `dart analyze` and the editor report the rules:

```dart
final class Settings {
  Settings();

  final bool enabled = true;
  final int fontSize = 14;
}
```

```text
warning - lib/settings.dart:4:14 - 'enabled' is a field, so it comes before the constructors and the methods. Move it to the top of the class. - fields_first
warning - lib/settings.dart:4:14 - The boolean 'enabled' is not named with 'is' in the affirmative. Name it with 'is' first, such as 'isEnabled', and rename its uses in other files with your editor. - boolean_name_is
warning - lib/settings.dart:5:13 - 'fontSize' is a field, so it comes before the constructors and the methods. Move it to the top of the class. - fields_first
```

With `fiber_lint` in the `dev_dependencies` of the package, `dart run fiber_lint:fix` applies the quick fixes to the whole package, and `dart run fiber_lint:fix lib/settings.dart` to some of its files.

Turn on either this plugin or a plugin that registers `commonLints` next to its own rules, never both: each common rule would be reported twice.

### In a plugin of your own

```dart
import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';
import 'package:fiber_lint/fiber_lint.dart';

final ExamplePlugin plugin = ExamplePlugin();

final class ExamplePlugin extends Plugin {
  @override
  String get name => 'example_lints';

  @override
  void register(PluginRegistry registry) => registry.registerLints(commonLints);
}
```

`package:fiber_lint/fixer.dart` gives the plugin a fix command with `runFixCommand`. See [`example/bin/main.dart`](https://github.com/d-fiber/fiber_lint/blob/main/example/bin/main.dart) for the list of the rules and the fix command.

The changes are in [CHANGELOG.md](https://github.com/d-fiber/fiber_lint/blob/main/CHANGELOG.md).
