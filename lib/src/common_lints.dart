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

import 'package:fiber_lint/src/fixes/comments/remove_fiber_ignore.dart';
import 'package:fiber_lint/src/fixes/parameters/rename_to_wildcard.dart';
import 'package:fiber_lint/src/fixes/parameters/write_parameter_positional.dart';
import 'package:fiber_lint/src/fixes/parameters/write_parameters_named.dart';
import 'package:fiber_lint/src/fixes/parity/write_parity_props.dart';
import 'package:fiber_lint/src/fixes/style/add_extension_suffix.dart';
import 'package:fiber_lint/src/fixes/style/convert_to_arrow_body.dart';
import 'package:fiber_lint/src/fixes/style/move_fields_first.dart';
import 'package:fiber_lint/src/fixes/style/remove_blank_line.dart';
import 'package:fiber_lint/src/fixes/style/rename_boolean.dart';
import 'package:fiber_lint/src/fixes/style/write_guard_on_one_line.dart';
import 'package:fiber_lint/src/fixes/style/write_map.dart';
import 'package:fiber_lint/src/lint.dart';
import 'package:fiber_lint/src/rules/comments/no_fiber_ignore.dart';
import 'package:fiber_lint/src/rules/imports/import_through_umbrella.dart';
import 'package:fiber_lint/src/rules/logging/use_log.dart';
import 'package:fiber_lint/src/rules/naming/no_open_word.dart';
import 'package:fiber_lint/src/rules/naming/no_scoped_verb.dart';
import 'package:fiber_lint/src/rules/naming/no_watch_word.dart';
import 'package:fiber_lint/src/rules/naming/root_selectors.dart';
import 'package:fiber_lint/src/rules/parameters/named_parameters_from_two.dart';
import 'package:fiber_lint/src/rules/parameters/positional_callback_parameters.dart';
import 'package:fiber_lint/src/rules/parameters/single_parameter_positional.dart';
import 'package:fiber_lint/src/rules/parameters/unused_callback_parameter.dart';
import 'package:fiber_lint/src/rules/parity/parity_missing_prop.dart';
import 'package:fiber_lint/src/rules/parity/parity_unknown_prop.dart';
import 'package:fiber_lint/src/rules/setup/initialized_flag.dart';
import 'package:fiber_lint/src/rules/style/boolean_name_is.dart';
import 'package:fiber_lint/src/rules/style/extension_name_suffix.dart';
import 'package:fiber_lint/src/rules/style/fields_first.dart';
import 'package:fiber_lint/src/rules/style/guard_on_one_line.dart';
import 'package:fiber_lint/src/rules/style/no_blank_line_between_fields.dart';
import 'package:fiber_lint/src/rules/style/prefer_arrow_body.dart';
import 'package:fiber_lint/src/rules/style/prefer_map_over_collection_for.dart';
import 'package:fiber_lint/src/rules/types/no_records.dart';
import 'package:fiber_lint/src/rules/types/single_value_holder.dart';

/// The default rules, which every plugin built on this package registers
/// next to its own.
///
/// Add a rule here when it is about how Dart is written, whatever the side.
///
/// The rules of the naming guide, `no_watch_word`, `no_scoped_verb`,
/// `root_selectors`, `initialized_flag` and `no_open_word`, are opt-in: a
/// package turns each one on under the `diagnostics:` of the plugin that
/// registers them, in its `analysis_options.yaml`, once its names follow
/// them:
///
/// ```yaml
/// plugins:
///   fiber_lint:
///     version: ^1.6.0
///     diagnostics:
///       no_watch_word: true
///       no_scoped_verb: true
///       root_selectors: true
///       initialized_flag: true
///       no_open_word: true
/// ```
final List<Lint> commonLints = <Lint>[
  Lint(rule: PreferArrowBody(), fixes: <FixFactory>[ConvertToArrowBody.new]),
  Lint(rule: PreferMapOverCollectionFor(), fixes: <FixFactory>[WriteMap.new]),
  Lint(rule: NamedParametersFromTwo(), fixes: <FixFactory>[WriteParametersNamed.new]),
  Lint(rule: SingleParameterPositional(), fixes: <FixFactory>[WriteParameterPositional.new]),
  Lint(rule: PositionalCallbackParameters()),
  Lint(rule: UseLog()),
  Lint(rule: FieldsFirst(), fixes: <FixFactory>[MoveFieldsFirst.new]),
  Lint(rule: ImportThroughUmbrella()),
  Lint(rule: SingleValueHolder()),
  Lint(rule: NoRecords()),
  Lint(rule: GuardOnOneLine(), fixes: <FixFactory>[WriteGuardOnOneLine.new]),
  Lint(rule: NoBlankLineBetweenFields(), fixes: <FixFactory>[RemoveBlankLine.new]),
  Lint(rule: ExtensionNameSuffix(), fixes: <FixFactory>[AddExtensionSuffix.new]),
  Lint(rule: BooleanNameIs(), fixes: <FixFactory>[RenameBoolean.new]),
  Lint(rule: UnusedCallbackParameter(), fixes: <FixFactory>[RenameToWildcard.new]),
  Lint(rule: NoFiberIgnore(), fixes: <FixFactory>[RemoveFiberIgnore.new]),
  Lint(rule: ParityMissingProp(), fixes: <FixFactory>[WriteParityProps.new]),
  Lint(rule: ParityUnknownProp(), fixes: <FixFactory>[WriteParityProps.new]),
  Lint(rule: NoWatchWord(), isOptIn: true),
  Lint(rule: NoScopedVerb(), isOptIn: true),
  Lint(rule: RootSelectors(), isOptIn: true),
  Lint(rule: InitializedFlag(), isOptIn: true),
  Lint(rule: NoOpenWord(), isOptIn: true),
];
