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

import 'dart:io';

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer_plugin/protocol/protocol_common.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:fiber_lint/src/error/common_lints_error_code.dart';
import 'package:fiber_lint/src/error/common_lints_exception.dart';
import 'package:fiber_lint/src/fixer/analysis_run.dart';
import 'package:fiber_lint/src/fixer/dart_fix_run.dart';
import 'package:fiber_lint/src/fixer/file_fix.dart';
import 'package:fiber_lint/src/fixer/fix_report.dart';
import 'package:fiber_lint/src/fixer/package_fix.dart';
import 'package:fiber_lint/src/fixer/reported_diagnostic.dart';
import 'package:fiber_lint/src/lint.dart';
import 'package:path/path.dart' as p;

/// Applies the quick fixes of `lints` to a whole package, or to some of its
/// files, the way the editor would apply them one by one.
///
/// The diagnostics come from `dart analyze`, so the fix sees exactly what
/// the editor and the CI see. Each pass applies the quick fixes of `lints`,
/// then has `dart fix` add every `const` the code can take (the codes of
/// `DartFixRun.codes`). A fix that lands inside another one, or that a
/// `const` makes possible, waits for the next pass, which analyzes the
/// package again; a pass with nothing left to fix is the last one. The
/// changed files are then formatted.
///
/// A quick fix may change other files of the package than the one of its
/// diagnostic, as the calls of a function whose parameter it writes
/// positional: those edits are applied with it, even in a file left out of
/// the targets, so that the package still compiles.
///
/// Only the files of the package are written: a target out of it, as `..`,
/// is refused, and a file linked from elsewhere is left alone. When the
/// quick fixes of a pass give the package new compile errors, or a file
/// cannot be written, the files of that pass are put back as they were and
/// the fix stops with a `CommonLintsException`.
///
/// ```dart
/// final report = await LintFixer(
///   directory: Directory.current,
///   lints: <Lint>[...commonLints, ...appLints],
/// ).fix(<String>['lib/tasks']);
/// ```
final class LintFixer {
  /// The most passes over the package, so that a fix that keeps finding
  /// work cannot loop. The passes stop before, at the first one that
  /// applies nothing.
  static const int maxPasses = 100;

  /// The root of the package.
  final Directory directory;
  final Map<String, List<FixFactory>> _fixes;
  final List<String> _edited = <String>[];

  /// The text of each file before the last pass of quick fixes wrote it,
  /// put back when that pass gave the package new compile errors.
  Map<String, String> _before = <String, String>{};

  /// The compile errors of the package before the last pass of quick fixes,
  /// counted by file and by code.
  Map<String, int> _errorsBefore = <String, int>{};

  /// A fixer of the package in [directory] for the rules of [lints].
  LintFixer({required this.directory, required List<Lint> lints})
    : _fixes = <String, List<FixFactory>>{
        for (final lint in lints)
          if (lint.fixes.isNotEmpty) lint.rule.name: lint.fixes,
      };

  /// The root of the package, its links resolved.
  String get _root => _resolved(p.normalize(directory.absolute.path));

  /// Fixes the files and folders of [targets], relative to [directory], or
  /// the whole package when [targets] is empty.
  ///
  /// Throws a [CommonLintsException] when a target does not exist or is
  /// out of the package, when a file cannot be written, or when the quick
  /// fixes of a pass give the package new compile errors: the files of
  /// that pass are then put back as they were.
  Future<FixReport> fix([List<String> targets = const <String>[]]) async {
    final roots = <String>[for (final target in targets) _absolute(target)];
    final fixes = <AppliedFix>[];
    for (var pass = 0; pass <= maxPasses; pass++) {
      final diagnostics = await AnalysisRun(directory).diagnostics();
      _checkNoNewErrors(diagnostics);
      if (pass == maxPasses) break;
      final targeted = <ReportedDiagnostic>[
        for (final diagnostic in diagnostics)
          if (_isTarget(path: diagnostic.path, roots: roots)) diagnostic,
      ];
      final fixable = <ReportedDiagnostic>[
        for (final diagnostic in targeted)
          if (_fixes.containsKey(diagnostic.code)) diagnostic,
      ];
      final constFixable = <ReportedDiagnostic>[
        for (final diagnostic in targeted)
          if (DartFixRun.codes.contains(diagnostic.code)) diagnostic,
      ];
      if (fixable.isEmpty && constFixable.isEmpty) break;
      _errorsBefore = _errorsOf(diagnostics);
      final applied = <AppliedFix>[
        if (fixable.isNotEmpty) ...await _pass(fixable),
        if (constFixable.isNotEmpty) ...await _constPass(roots: roots, diagnostics: constFixable),
      ];
      fixes.addAll(applied);
      if (applied.isEmpty) break;
    }
    final files = FixReport(fixes).files;
    return FixReport(fixes, formatFailure: await _format(<String>{...files, ..._edited}.toList()));
  }

  String _absolute(String target) {
    final path = p.normalize(p.absolute(directory.path, target));
    if (FileSystemEntity.typeSync(path) == FileSystemEntityType.notFound) {
      throw CommonLintsException(
        code: CommonLintsErrorCode.targetNotFound,
        message: '$target does not exist in ${directory.path}.',
      );
    }
    final root = _root;
    final resolved = _resolved(path);
    if (resolved != root && !p.isWithin(root, resolved)) {
      throw CommonLintsException(
        code: CommonLintsErrorCode.targetOutsidePackage,
        message: '$target is not inside the package ${directory.path}: only its own files are fixed.',
      );
    }
    return path;
  }

  /// [path] with its links resolved, or [path] itself when it cannot be.
  static String _resolved(String path) {
    try {
      return p.normalize(File(path).resolveSymbolicLinksSync());
    } on FileSystemException {
      return path;
    }
  }

  /// Whether [path], its links resolved, is a file of the package.
  bool _isInPackage(String path) => p.isWithin(_root, _resolved(path));

  bool _isTarget({required String path, required List<String> roots}) =>
      roots.isEmpty || roots.any((root) => root == path || p.isWithin(root, path));

  /// The compile errors of [diagnostics], counted by file and by code.
  static Map<String, int> _errorsOf(List<ReportedDiagnostic> diagnostics) {
    final errors = <String, int>{};
    for (final diagnostic in diagnostics) {
      if (diagnostic.isError) {
        final key = '${diagnostic.path}: ${diagnostic.code}';
        errors[key] = (errors[key] ?? 0) + 1;
      }
    }
    return errors;
  }

  /// Puts back the files of the last pass of quick fixes and throws when
  /// [diagnostics] hold a compile error that was not there before it.
  void _checkNoNewErrors(List<ReportedDiagnostic> diagnostics) {
    final before = _before;
    if (before.isEmpty) return;
    _before = <String, String>{};
    final added = <String>[
      for (final entry in _errorsOf(diagnostics).entries)
        if (entry.value > (_errorsBefore[entry.key] ?? 0)) entry.key,
    ];
    if (added.isEmpty) return;
    _restore(before);
    throw CommonLintsException(
      code: CommonLintsErrorCode.fixBrokeCode,
      message:
          'The quick fixes gave the package new compile errors (${added.join(', ')}), '
          'so the files they changed in that pass were put back as they were.',
    );
  }

  /// Writes back the text of each file of [contents].
  static void _restore(Map<String, String> contents) {
    for (final entry in contents.entries) {
      try {
        File(entry.key).writeAsStringSync(entry.value);
      } on FileSystemException {
        continue;
      }
    }
  }

  Future<List<AppliedFix>> _constPass({
    required List<String> roots,
    required List<ReportedDiagnostic> diagnostics,
  }) async {
    final run = DartFixRun(directory);
    final targets = roots.isEmpty
        ? <String>[p.normalize(directory.absolute.path)]
        : <String>[
            for (final root in roots)
              if (diagnostics.any((diagnostic) => _isTarget(path: diagnostic.path, roots: <String>[root]))) root,
          ];
    return <AppliedFix>[for (final target in targets) ...await run.apply(target)];
  }

  Future<List<AppliedFix>> _pass(List<ReportedDiagnostic> diagnostics) async {
    final collection = AnalysisContextCollection(includedPaths: <String>[p.normalize(directory.absolute.path)]);
    final applied = <AppliedFix>[];
    try {
      final fixes = <PackageFix>[];
      final paths = <String>{for (final diagnostic in diagnostics) diagnostic.path};
      for (final path in paths) {
        fixes.addAll(
          await _fixesIn(
            collection: collection,
            path: path,
            diagnostics: <ReportedDiagnostic>[
              for (final diagnostic in diagnostics)
                if (diagnostic.path == path) diagnostic,
            ],
          ),
        );
      }
      final kept = PackageFix.separate(fixes);
      final edited = <String, List<FileFix>>{};
      for (final fix in kept) {
        for (final file in fix.files) {
          edited.putIfAbsent(file.path, () => <FileFix>[]).add(file);
        }
        applied.add(AppliedFix(code: fix.code, path: fix.path));
      }
      _write(edited);
    } finally {
      await collection.dispose();
    }
    return applied;
  }

  /// Applies the fixes of each file of [edited], all or none: when a file
  /// cannot be read or written, the files already written are put back.
  void _write(Map<String, List<FileFix>> edited) {
    final before = <String, String>{};
    try {
      for (final entry in edited.entries) {
        final file = File(entry.key);
        final content = file.readAsStringSync();
        before[entry.key] = content;
        file.writeAsStringSync(FileFix.apply(content: content, fixes: entry.value));
        if (!_edited.contains(entry.key)) _edited.add(entry.key);
      }
    } on FileSystemException catch (error) {
      _restore(before);
      throw CommonLintsException(
        code: CommonLintsErrorCode.writeFailed,
        message: '${error.path ?? 'A file'} could not be written: ${error.message}. Nothing of that pass was kept.',
        cause: error,
      );
    }
    _before = before;
  }

  Future<List<PackageFix>> _fixesIn({
    required AnalysisContextCollection collection,
    required String path,
    required List<ReportedDiagnostic> diagnostics,
  }) async {
    if (!_isInPackage(path)) return const <PackageFix>[];
    final session = collection.contextFor(path).currentSession;
    final library = await session.getResolvedLibraryContaining(path);
    if (library is! ResolvedLibraryResult) return const <PackageFix>[];
    final unit = library.unitWithPath(path);
    if (unit == null) return const <PackageFix>[];
    final fixes = <PackageFix>[];
    for (final diagnostic in diagnostics) {
      final fix = await _fix(library: library, unit: unit, diagnostic: diagnostic);
      if (fix != null) {
        fixes.add(fix);
      }
    }
    return fixes;
  }

  /// The first fix of [diagnostic] that changes the code, with its edits in
  /// every file of the package it touches. A fix that would write a file
  /// out of the package, through a link too, is left out: the package
  /// would no longer match its other files.
  Future<PackageFix?> _fix({
    required ResolvedLibraryResult library,
    required ResolvedUnitResult unit,
    required ReportedDiagnostic diagnostic,
  }) async {
    for (final factory in _fixes[diagnostic.code]!) {
      final producer = factory(
        context: CorrectionProducerContext.createResolved(
          libraryResult: library,
          unitResult: unit,
          applyingBulkFixes: true,
          selectionOffset: diagnostic.offset,
          selectionLength: diagnostic.length,
        ),
      );
      final builder = ChangeBuilder(session: unit.session);
      await producer.compute(builder);
      final own = <SourceEdit>[];
      final others = <FileFix>[];
      var isOutside = false;
      for (final fileEdit in builder.sourceChange.edits) {
        if (fileEdit.edits.isEmpty) continue;
        if (fileEdit.file == unit.path) {
          own.addAll(fileEdit.edits);
        } else if (_isInPackage(fileEdit.file)) {
          others.add(FileFix(code: diagnostic.code, path: fileEdit.file, edits: fileEdit.edits));
        } else {
          isOutside = true;
        }
      }
      final fix = FileFix(code: diagnostic.code, path: unit.path, edits: own);
      if (!isOutside && own.isNotEmpty && fix.changes(unit.content)) return PackageFix(<FileFix>[fix, ...others]);
    }
    return null;
  }

  /// Formats [files], and gives why `dart format` failed, or `null`.
  Future<String?> _format(List<String> files) async {
    if (files.isEmpty) return null;
    final ProcessResult result;
    try {
      result = await Process.run(Platform.resolvedExecutable, <String>[
        'format',
        ...files,
      ], workingDirectory: directory.path);
    } on ProcessException catch (error) {
      return 'dart format could not start: ${error.message}';
    }
    if (result.exitCode == 0) return null;
    final output = '${result.stderr}'.trim();
    return output.isEmpty ? 'dart format ended with the exit code ${result.exitCode}.' : output;
  }
}
