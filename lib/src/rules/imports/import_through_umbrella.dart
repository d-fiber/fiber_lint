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

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

/// The packages inside Fiber, which a project reaches through its umbrella
/// packages only.
const List<String> fiberInnerPackages = <String>[
  'fiber_analytika_app',
  'fiber_analytika_foundation',
  'fiber_analytika_services',
  'fiber_database',
  'fiber_database_devtools',
  'fiber_env',
  'fiber_json',
  'fiber_lint',
  'fiber_log',
  'fiber_network_media_app',
  'fiber_network_media_foundation',
  'fiber_network_media_services',
  'fiber_observable',
  'fiber_parity',
];

/// A warning on an import or an export of a package inside Fiber, such as
/// `package:fiber_log/fiber_log.dart`: a project imports its umbrella
/// packages, which bring these packages and set them up.
///
/// An umbrella package exports what a project may use, so the app never
/// reaches what belongs to the services, like reading the logs.
///
/// The generated files, which their builders write with these imports, are
/// not reported.
final class ImportThroughUmbrella extends AnalysisRule {
  /// The diagnostic: `{0}` is the package imported.
  static const LintCode code = LintCode(
    'import_through_umbrella',
    '{0} is a package inside Fiber, which a project does not import.',
    correctionMessage:
        "Import 'package:fiber_app/fiber_app.dart' in the app, or "
        "'package:fiber_services/fiber_services.dart' in the services.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugins register it.
  ImportThroughUmbrella()
    : super(
        name: 'import_through_umbrella',
        description:
            'The packages inside Fiber are imported through fiber_app and '
            'fiber_services.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(rule: this, context: context);
    registry
      ..addImportDirective(this, visitor)
      ..addExportDirective(this, visitor);
  }
}

/// Reports the directives that break [ImportThroughUmbrella].
final class _Visitor extends SimpleAstVisitor<void> {
  final ImportThroughUmbrella rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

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
    final path = context.currentUnit?.file.path ?? '';
    if (!value.startsWith('package:') || path.endsWith('.g.dart')) return;
    final name = value.substring('package:'.length).split('/').first;
    if (fiberInnerPackages.contains(name)) {
      rule.reportAtNode(uri, arguments: <Object>[name]);
    }
  }
}
