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

/// The ends of the names of the files that the usual generators write:
/// build_runner parts, freezed, mockito, auto_route, injectable and
/// protobuf.
const List<String> _generatedSuffixes = <String>[
  '.g.dart',
  '.freezed.dart',
  '.mocks.dart',
  '.gr.dart',
  '.config.dart',
  '.pb.dart',
  '.pbenum.dart',
  '.pbjson.dart',
  '.pbserver.dart',
];

/// The words of the header a generator writes at the top of a file, as
/// `// GENERATED CODE - DO NOT MODIFY BY HAND`.
final RegExp _generatedHeader = RegExp('generated code', caseSensitive: false);

/// Whether the file of [path], whose text is [content], is written by a
/// generator: its name ends as the files of the usual generators do, or
/// the comments at its top say it is generated code. The rules leave such
/// a file alone, since a new run of the generator would write it again.
///
/// ```dart
/// if (isGeneratedFile(path: unit.file.path, content: unit.content)) return;
/// ```
bool isGeneratedFile({required String path, String content = ''}) =>
    _generatedSuffixes.any(path.endsWith) || _generatedHeader.hasMatch(_header(content));

/// Whether the file that [context] checks is written by a generator, as
/// [isGeneratedFile] tells.
bool isGeneratedUnit(RuleContext context) {
  final unit = context.currentUnit;
  return unit != null && isGeneratedFile(path: unit.file.path, content: unit.content);
}

/// The comments and blank lines at the top of [content], before its code.
String _header(String content) {
  final lines = <String>[];
  for (final line in content.split('\n')) {
    final text = line.trim();
    if (text.isNotEmpty && !text.startsWith('//')) break;
    lines.add(text);
  }
  return lines.join('\n');
}
