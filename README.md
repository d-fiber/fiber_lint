<h1 align="center">fiber_lint</h1>

<p align="center">
  <strong>The default lint rules of Fiber projects, with their quick fixes and a command that applies them.</strong>
</p>

<p align="center">
  <a href="https://pub.dev/packages/fiber_lint"><img src="https://img.shields.io/pub/v/fiber_lint.svg" alt="pub version"></a>
  <a href="https://github.com/d-fiber/fiber_lint/actions/workflows/ci.yml"><img src="https://github.com/d-fiber/fiber_lint/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://pub.dev/packages/fiber_lint/score"><img src="https://img.shields.io/pub/points/fiber_lint" alt="pub points"></a>
  <a href="https://github.com/d-fiber/fiber_lint/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-proprietary-lightgrey.svg" alt="License"></a>
</p>

<p align="center">
  <a href="https://pub.dev/documentation/fiber_lint/latest/">API reference</a> |
  <a href="https://github.com/d-fiber/fiber_lint/blob/main/example/bin/main.dart">Example</a> |
  <a href="https://github.com/d-fiber/fiber_lint/blob/main/CHANGELOG.md">Changelog</a>
</p>

A package turns the analyzer plugin on to get the rules, or a plugin of its own registers them next to its own rules. The package is pure Dart, as the analysis server needs to compile a plugin.

## Features

- **One line to turn on.** The plugin runs in `dart analyze` and in the editor, with no plugin of your own to write.
- **Quick fixes.** Many rules come with a fix your editor applies, such as renaming a boolean with `is` or writing a body with `=>`.
- **A fix command.** `dart run fiber_lint:fix` applies the quick fixes to a whole package, or to some of its files, then formats what it changed.
- **Reusable.** `commonLints` registers the same rules in a plugin of your own, and `runFixCommand` gives that plugin its fix command.

## Installation

```sh
dart pub add dev:fiber_lint
```

The fix command needs the package in `dev_dependencies`. A plugin of your own takes it in `dependencies` instead, with `dart pub add fiber_lint`.

## Quick start

Turn the plugin on in the `analysis_options.yaml` of the package:

```yaml
plugins:
  fiber_lint: ^1.6.0
```

After the first `pub get`, restart the analysis server once so it loads the plugin. Then `dart analyze` and the editor report the rules:

```dart
final class Settings {
  Settings();

  final bool enabled = true;
}
```

```text
warning - lib/settings.dart:4:14 - 'enabled' is a field, so it comes before the constructors and the methods. Move it to the top of the class. - fields_first
warning - lib/settings.dart:4:14 - The boolean 'enabled' is not named with 'is' in the affirmative. Name it with 'is' first, such as 'isEnabled', and rename its uses in other files with your editor. - boolean_name_is
```

`dart run fiber_lint:fix` then applies the quick fixes to the whole package, and `dart run fiber_lint:fix lib/settings.dart` to some of its files.

## Opt-in rules

The rules of the naming guide stay off until a package turns them on, rule by rule, under the `diagnostics:` of the plugin, once its names follow them:

```yaml
plugins:
  fiber_lint:
    version: ^1.6.0
    diagnostics:
      no_watch_word: true
      no_scoped_verb: true
      root_selectors: true
      initialized_flag: true
      no_open_word: true
```

- `no_watch_word`: no declared name holds the word `watch`; a stream is named `stream`, a callback subscription `follow`. It reads the generated files too, so a generator that writes the word is seen.
- `no_scoped_verb`: a method is named after its operation, not its scope: `all.delete()` rather than `deleteAll()`, `key(id).get()` rather than `findById(id)`.
- `root_selectors`: a DAO, a store, a cache or a book reads and writes through a selector and an operation, and a class with `initialize` tears down with `dispose`, not `close`.
- `initialized_flag`: a class with `initialize` exposes `Observable<bool> isInitialized`, and `initialize` returns nothing.
- `no_open_word`: the setup of a class is named `initialize`, not `open`. Only the setup is read: a static `open` that builds its class, a function `open...` that builds a class with a `close` or `dispose`, an `open...` method or an `isOpen` flag next to `initialize`. `RouteNavigation.open(location)`, `Permissions.openSettings()` or `File.openRead()` stay.

The API reference of each rule says what it reports and what it leaves alone. With a plugin that registers `commonLints`, as `fiber_app_lints`, a package turns them on under the `diagnostics:` of that plugin.

## In a plugin of your own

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

Turn on either this plugin or a plugin that registers `commonLints`, never both: each common rule would be reported twice.

## Documentation

- [API reference](https://pub.dev/documentation/fiber_lint/latest/) for `Lint`, `commonLints` and `package:fiber_lint/fixer.dart`.
- [Example](https://github.com/d-fiber/fiber_lint/blob/main/example/bin/main.dart) for the list of the rules and the fix command.
- [Changelog](https://github.com/d-fiber/fiber_lint/blob/main/CHANGELOG.md) for every rule and the changes of each version.

## Testing

`dart test` runs every test but the slow ones, tagged `slow`, which measure the time of the rules on huge libraries. Run them with:

```sh
dart test --run-skipped --tags slow
```

## License

Copyright (C) 2026 Fiber. All rights reserved. The terms are in [LICENSE](https://github.com/d-fiber/fiber_lint/blob/main/LICENSE).
