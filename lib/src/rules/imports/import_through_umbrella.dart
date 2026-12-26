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

import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_lint/src/analysis/library/generated_file.dart';
import 'package:fiber_lint/src/analysis/library/package_names.dart';
import 'package:fiber_lint/src/base/rule/code_rule.dart';
import 'package:fiber_lint/src/base/rule/rule_visitor.dart';

/// The packages inside Fiber, which a project reaches through its umbrella
/// packages only: every package fiber_app and fiber_services depend on,
/// directly or through each other, and the parts that pair with them. The
/// analyzer plugins of the umbrella packages, fiber_app_lints and
/// fiber_services_lints, are among them: they build on fiber_lint, and a
/// project turns them on in its `analysis_options.yaml`.
const List<String> fiberInnerPackages = <String>[
  'fiber_analytika',
  'fiber_app_analytika',
  'fiber_app_blackbox',
  'fiber_app_chrono',
  'fiber_app_lints',
  'fiber_app_network_media',
  'fiber_blackbox',
  'fiber_chrono',
  'fiber_database',
  'fiber_database_devtools',
  'fiber_env',
  'fiber_json',
  'fiber_lint',
  'fiber_log',
  'fiber_network_media',
  'fiber_observable',
  'fiber_parity',
  'fiber_services_analytika',
  'fiber_services_blackbox',
  'fiber_services_chrono',
  'fiber_services_lints',
  'fiber_services_network_media',
];

/// The packages a project may import directly: the umbrella packages, which
/// bring the packages of [fiberInnerPackages], set them up and export what a
/// project may use of them, and fiber_app_spec, the spec that fiber_app,
/// Forge and the command line share. Their own files, and those of their
/// `example/` package, import the inner packages.
const List<String> fiberUmbrellaPackages = <String>['fiber_app', 'fiber_app_spec', 'fiber_services'];

/// A warning on an import or an export of a package inside Fiber, such as
/// `package:fiber_log/fiber_log.dart`: a project imports its umbrella
/// packages, which bring these packages and set them up.
///
/// An umbrella package exports what a project may use, so the app never
/// reaches what belongs to the services, like reading the logs.
///
/// The generated files, which their builders write with these imports, are
/// not reported, nor the files of a package inside Fiber or of an umbrella
/// package, and of its `example/` package: an inner package builds on the
/// others, and its tests and its example use it by its name; an umbrella
/// package brings the inner packages and exports them. fiber_app_spec, which
/// a project imports directly too, is left alone in the same way.
final class ImportThroughUmbrella extends CodeRule {
  /// The diagnostic: `{0}` is the package imported.
  static const LintCode code = LintCode(
    'import_through_umbrella',
    '{0} is a package inside Fiber, which a project does not import.',
    correctionMessage: 'Import the umbrella package of the project, which exports what it may use of {0}.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  ImportThroughUmbrella()
    : super(
        code: code,
        description:
            'The packages inside Fiber are imported through the umbrella '
            'packages of the project.',
      );

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addImportDirective(this, visitor)
      ..addExportDirective(this, visitor);
  }
}

/// Reports the directives that break [ImportThroughUmbrella].
final class _Visitor extends RuleVisitor<ImportThroughUmbrella> {
  /// Whether the file checked belongs to a package inside Fiber or to an
  /// umbrella package, or to the example package of one, read once for the
  /// file.
  late final bool _isInFiberPackage = _readIsInFiberPackage();

  _Visitor({required super.rule, required super.context});

  @override
  void visitImportDirective(ImportDirective node) => _checkDirective(node);

  @override
  void visitExportDirective(ExportDirective node) => _checkDirective(node);

  /// Checks the URI of [node] and those of its conditions, as in
  /// `import 'stub.dart' if (dart.library.io) 'package:fiber_log/log.dart'`.
  void _checkDirective(NamespaceDirective node) {
    _check(node.uri);
    for (final configuration in node.configurations) {
      _check(configuration.uri);
    }
  }

  void _check(StringLiteral uri) {
    final value = uri.stringValue ?? '';
    if (!value.startsWith('package:') || isGeneratedUnit(context)) return;
    final name = value.substring('package:'.length).split('/').first;
    if (fiberInnerPackages.contains(name) && !_isInFiberPackage) {
      rule.reportAtNode(uri, arguments: <Object>[name]);
    }
  }

  /// Whether the nearest `pubspec.yaml` above the file checked names a
  /// package inside Fiber or an umbrella package, or, in an `example`
  /// folder, the one above it.
  bool _readIsInFiberPackage() {
    final file = context.currentUnit?.file;
    return file != null &&
        enclosingPackageNames(file)
            .any((name) => fiberInnerPackages.contains(name) || fiberUmbrellaPackages.contains(name));
  }
}
