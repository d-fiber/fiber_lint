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

/// One diagnostic of the report of `dart analyze`: its [code] at [offset]
/// in the file [path].
final class ReportedDiagnostic {
  /// The name of the rule, such as `prefer_arrow_body`.
  final String code;

  /// The absolute path of the file.
  final String path;

  /// Where the diagnostic starts in the file.
  final int offset;

  /// How many characters it covers.
  final int length;

  /// Whether it is a compile error, which the fix must never add.
  final bool isError;

  /// The diagnostic [code] on [length] characters from [offset] in [path].
  const ReportedDiagnostic({
    required this.code,
    required this.path,
    required this.offset,
    required this.length,
    this.isError = false,
  });

  /// The diagnostic of [json], one entry of `diagnostics` in the report of
  /// `dart analyze --format=json`, or `null` when an entry has another
  /// shape.
  static ReportedDiagnostic? fromJson(Object? json) {
    if (json case {
      'code': final String code,
      'location': {
        'file': final String path,
        'range': {'start': {'offset': final int start}, 'end': {'offset': final int end}},
      },
    }) {
      return ReportedDiagnostic(
        code: code,
        path: path,
        offset: start,
        length: end - start,
        isError: json['severity'] == 'ERROR',
      );
    }
    return null;
  }
}
