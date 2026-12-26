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

import 'package:analysis_server_plugin/registry.dart';
import 'package:analysis_server_plugin/src/correction/fix_generators.dart';
import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer/src/lint/config.dart';
import 'package:fiber_lint/fiber_lint.dart';
import 'package:test/test.dart';

import '../support/final_locals.dart';

/// A registry that keeps what a plugin registers in it.
final class _Registry implements PluginRegistry {
  final List<String> warningRules = <String>[];
  final List<String> lintRules = <String>[];
  final Map<String, int> fixCounts = <String, int>{};

  @override
  void registerWarningRule(AbstractAnalysisRule rule) => warningRules.add(rule.name);

  @override
  void registerLintRule(AbstractAnalysisRule rule) => lintRules.add(rule.name);

  @override
  void registerFixForRule(DiagnosticCode code, ProducerGenerator generator) =>
      fixCounts.update(code.lowerCaseName, (count) => count + 1, ifAbsent: () => 1);

  @override
  void registerAssist(ProducerGenerator generator) {}

  @override
  Iterable<AbstractAnalysisRule> enabled(Map<String, RuleConfig> ruleConfigs) => const <AbstractAnalysisRule>[];
}

void main() {
  test('a rule is a warning, on as soon as the plugin is', () {
    // Arrange
    final registry = _Registry();

    // Act
    registry.registerLints(<Lint>[
      Lint(rule: FinalLocals(), fixes: <FixFactory>[MakeFinal.new, WriteNothing.new]),
    ]);

    // Assert
    expect(registry.warningRules, <String>['prefer_final_locals']);
    expect(registry.lintRules, isEmpty);
    expect(registry.fixCounts, <String, int>{'prefer_final_locals': 2});
  });

  test('an opt-in rule waits for analysis_options.yaml to turn it on', () {
    // Arrange
    final registry = _Registry();

    // Act
    registry.registerLints(<Lint>[Lint(rule: FinalLocals(), isOptIn: true)]);

    // Assert
    expect(registry.lintRules, <String>['prefer_final_locals']);
    expect(registry.warningRules, isEmpty);
    expect(registry.fixCounts, isEmpty);
  });

  test('the default rules are registered with their fixes', () {
    // Arrange
    final registry = _Registry();

    // Act
    registry.registerLints(commonLints);

    // Assert
    expect(<String>[...registry.warningRules, ...registry.lintRules], hasLength(commonLints.length));
    expect(registry.fixCounts.keys, contains('prefer_arrow_body'));
  });

  test('the rules of the naming guide wait for analysis_options.yaml to turn them on', () {
    // Arrange
    final registry = _Registry();

    // Act
    registry.registerLints(commonLints);

    // Assert
    expect(registry.lintRules, <String>[
      'no_watch_word',
      'no_scoped_verb',
      'root_selectors',
      'initialized_flag',
      'no_open_word',
    ]);
  });
}
