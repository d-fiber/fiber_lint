# fiber_lint

[![pub package](https://img.shields.io/pub/v/fiber_lint.svg)](https://pub.dev/packages/fiber_lint)
[![CI](https://github.com/d-fiber/fiber_lint/actions/workflows/ci.yml/badge.svg)](https://github.com/d-fiber/fiber_lint/actions/workflows/ci.yml)

The default lint rules of Fiber projects.

It is not an analyzer plugin of its own: a plugin registers its rules, with their quick fixes, next to the rules of its own, and its fix command applies those quick fixes to a whole package. The package is pure Dart, as the analysis server needs to compile a plugin.

## Installation

```sh
dart pub add fiber_lint
```

## Usage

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
