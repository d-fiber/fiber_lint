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
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';

/// A value a rule reads from every file of the library it checks, read
/// once per library: the rule visits each file of a library in turn, and
/// only reads the files again when it moves on to another library.
///
/// ```dart
/// final LibraryCache<TornOffFunctions> _tornOff = LibraryCache<TornOffFunctions>(TornOffFunctions.of);
///
/// if (_tornOff.of(context).contains(function)) return;
/// ```
final class LibraryCache<T extends Object> {
  final T Function(List<CompilationUnit> units) _read;
  LibraryElement? _library;
  T? _value;

  /// The cache of what [read] gives from the files of a library.
  LibraryCache(T Function(List<CompilationUnit> units) read) : _read = read;

  /// The value of the library of [context].
  T of(RuleContext context) {
    final library = context.libraryElement;
    final cached = _value;
    if (cached != null && identical(library, _library)) return cached;
    _library = library;
    return _value = _read(<CompilationUnit>[for (final unit in context.allUnits) unit.unit]);
  }
}
