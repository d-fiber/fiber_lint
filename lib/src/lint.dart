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

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/registry.dart';
import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/dart/analysis/results.dart';

/// Creates the quick fix of a rule, as `MyFix.new`.
typedef FixFactory = CorrectionProducer<ParsedUnitResult> Function({required CorrectionProducerContext context});

/// A rule and its quick fixes, registered together.
///
/// Every rule of a plugin is declared as a [Lint] in the list of its
/// package, so adding a rule is one line, and a fix can never be registered
/// for a rule the plugin forgot:
///
/// ```dart
/// final List<Lint> appLints = <Lint>[
///   Lint(rule: MyRule(), fixes: <FixFactory>[MyFix.new]),
/// ];
/// ```
///
/// The rule is a warning, so it is on as soon as the plugin is. A rule that
/// asks for a habit not every project shares is opt-in instead: a project
/// turns it on under `diagnostics:` of the plugin.
///
/// ```dart
/// Lint(rule: UnguardedNotify(), isOptIn: true),
/// ```
final class Lint {
  /// What is reported.
  final AnalysisRule rule;

  /// The quick fixes offered on each diagnostic of [rule].
  final List<FixFactory> fixes;

  /// Whether [rule] stays off until `analysis_options.yaml` turns it on.
  final bool isOptIn;

  /// The [rule] with its [fixes].
  const Lint({required this.rule, this.fixes = const <FixFactory>[], this.isOptIn = false});

  /// Registers [rule] and its [fixes] in [registry].
  void register(PluginRegistry registry) {
    if (isOptIn) {
      registry.registerLintRule(rule);
    } else {
      registry.registerWarningRule(rule);
    }
    for (final fix in fixes) {
      registry.registerFixForRule(rule.diagnosticCode, fix);
    }
  }
}

/// Registers whole lists of [Lint] in a plugin.
extension LintRegistryExtension on PluginRegistry {
  /// Registers each of [lints], with its fixes.
  ///
  /// ```dart
  /// @override
  /// void register(PluginRegistry registry) =>
  ///     registry.registerLints(<Lint>[...commonLints, ...appLints]);
  /// ```
  void registerLints(List<Lint> lints) {
    for (final lint in lints) {
      lint.register(this);
    }
  }
}
