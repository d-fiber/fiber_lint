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
import 'package:fiber_lint/main.dart';
import 'package:test/test.dart';

/// A registry that keeps the names of the rules a plugin registers in it.
final class _Registry implements PluginRegistry {
  final List<String> rules = <String>[];
  final Set<String> fixedRules = <String>{};

  @override
  void registerWarningRule(AbstractAnalysisRule rule) => rules.add(rule.name);

  @override
  void registerLintRule(AbstractAnalysisRule rule) => rules.add(rule.name);

  @override
  void registerFixForRule(DiagnosticCode code, ProducerGenerator generator) => fixedRules.add(code.lowerCaseName);

  @override
  void registerAssist(ProducerGenerator generator) {}

  @override
  Iterable<AbstractAnalysisRule> enabled(Map<String, RuleConfig> ruleConfigs) => const <AbstractAnalysisRule>[];
}

void main() {
  test('the plugin is named after the package', () {
    // Arrange
    final name = plugin.name;

    // Assert
    expect(name, 'fiber_lint');
  });

  test('the plugin registers the default rules once, with their fixes', () {
    // Arrange
    final registry = _Registry();

    // Act
    plugin.register(registry);

    // Assert
    expect(registry.rules, <String>[for (final lint in commonLints) lint.rule.name]);
    expect(registry.fixedRules, <String>{
      for (final lint in commonLints)
        if (lint.fixes.isNotEmpty) lint.rule.name,
    });
  });
}
