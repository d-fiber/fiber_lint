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

import 'package:analyzer/dart/element/type.dart';

/// The name of a boolean, read the way `boolean_name_is` reads it: `is`
/// first, then what holds, in the affirmative, as `isEnabled`.
///
/// Gives what the rule reports and the name it suggests:
///
/// ```dart
/// const BooleanName('enabled').suggestion; // isEnabled
/// const BooleanName('isNotReady').isNegative; // true
/// const BooleanName('_isEnabled').isWellNamed; // true
/// ```
final class BooleanName {
  /// The first word of the name of a boolean.
  static const String prefix = 'is';

  /// The words that negate what follows them, as in `isNotReady` or
  /// `isNonNull`.
  static const List<String> negations = <String>['Not', 'Non', 'No'];

  /// The negative words that have an obvious affirmative, as `isDisabled`
  /// for `isEnabled`.
  static const Map<String, String> opposites = <String, String>{
    'Disabled': 'Enabled',
    'Disconnected': 'Connected',
    'Inactive': 'Active',
    'Incomplete': 'Complete',
    'Invalid': 'Valid',
    'Invisible': 'Visible',
    'Unavailable': 'Available',
    'Unchecked': 'Checked',
    'Unknown': 'Known',
    'Unmounted': 'Mounted',
    'Unreachable': 'Reachable',
    'Unsaved': 'Saved',
    'Unselected': 'Selected',
    'Unsupported': 'Supported',
  };

  /// The words of a domain that start like a negation but say what holds,
  /// as `isUnread` for a message nobody opened yet, or `isUnique`: they are
  /// never read as the negation of another word.
  static const List<String> domainWords = <String>[
    'Undo',
    'Unicode',
    'Uniform',
    'Union',
    'Unique',
    'Unit',
    'Universal',
    'Unread',
  ];

  /// The words that already say how a boolean reads, as `canRetry` or
  /// `hasError`: `is` in front of them gives no English, as `isCanRetry`,
  /// so no name is suggested, and the name is chosen by hand, as
  /// `isRetryAllowed`.
  static const List<String> modals = <String>[
    'can',
    'could',
    'did',
    'does',
    'had',
    'has',
    'have',
    'may',
    'might',
    'must',
    'needs',
    'shall',
    'should',
    'was',
    'were',
    'will',
    'would',
  ];

  /// The negative names that Dart itself gives, as `isNotEmpty` on its
  /// collections and strings, kept on a type that answers the same
  /// question.
  static const List<String> dartNames = <String>['isNotEmpty'];

  /// The types that hold a boolean that changes, named as the boolean
  /// itself: `Observable<bool> get isOnline`.
  static const List<String> holders = <String>['Observable', 'ValueListenable', 'Stream'];

  /// The name, with its leading underscores.
  final String name;

  /// The reading of [name].
  const BooleanName(this.name);

  /// Whether [name] starts with `is` and a capital, and says what holds in
  /// the affirmative.
  bool get isWellNamed => _isPrefixed && (!isNegative || dartNames.contains(_bare));

  /// Whether [name], or [name] with `is` first, says what does not hold, as
  /// `isNotReady` or `disabled`.
  bool get isNegative => _negation(_prefixed) != null;

  /// [name] with `is` first, as `isEnabled` for `enabled`, or `null` when
  /// [name] already starts with `is`, when that name is negative, as
  /// `isDisabled`, or when [name] starts with a modal, as `canRetry`.
  /// `null` as well when [name] holds a `$` or an underscore after its
  /// leading ones, as `is_enabled`: no name with `is` first would then be
  /// well named, so a rename would be reported again.
  String? get renamed => _isPrefixed || isNegative || isModal || _isUnusual ? null : _prefixed;

  /// Whether [name] starts with a word of [modals], as `canRetry`.
  bool get isModal => modals.any((word) => _startsWithWord(text: _bare, word: word, isWholeTextAllowed: true));

  /// The name to suggest: [renamed], or the affirmative of a negative name,
  /// as `isReady` for `isNotReady` and `isEnabled` for `disabled`, or `null`
  /// when there is no obvious one, as for `isNoNetwork`.
  String? get suggestion {
    if (_isUnusual) return null;
    final renamed = this.renamed;
    if (renamed != null) return renamed;
    final prefixed = _prefixed;
    final negation = _negation(prefixed);
    if (negation == null) return null;
    final rest = prefixed.substring(_underscores.length + prefix.length + negation.length);
    final opposite = opposites[negation];
    if (opposite != null) return '$_underscores$prefix$opposite$rest';
    if (negation == 'No' || rest.isEmpty) return null;
    return '$_underscores$prefix$rest';
  }

  String get _underscores => RegExp('^_*').firstMatch(name)?.group(0) ?? '';

  String get _bare => name.substring(_underscores.length);

  bool get _isUnusual => _bare.contains(r'$') || _bare.contains('_');

  bool get _isPrefixed => _startsWithWord(text: _bare, word: prefix);

  String get _prefixed {
    if (_isPrefixed) return name;
    final bare = _bare;
    final capitalized = bare.isEmpty ? bare : '${bare[0].toUpperCase()}${bare.substring(1)}';
    return '$_underscores$prefix$capitalized';
  }

  /// Whether [type] is `bool`, nullable or not, or holds one that changes:
  /// `Observable<bool>`, `ValueListenable<bool>` (a `ValueNotifier<bool>`
  /// included) or `Stream<bool>`.
  static bool holdsBoolean(DartType? type) {
    if (type == null) return false;
    if (type.isDartCoreBool) return true;
    if (type is! InterfaceType) return false;
    return <InterfaceType>[type, ...type.allSupertypes].any(
      (candidate) =>
          holders.contains(candidate.element.name) &&
          candidate.typeArguments.length == 1 &&
          candidate.typeArguments.first.isDartCoreBool,
    );
  }

  /// The negative word right after `is` in [prefixed], or `null`.
  String? _negation(String prefixed) {
    final rest = prefixed.substring(_underscores.length + prefix.length);
    if (domainWords.any((word) => _startsWithWord(text: rest, word: word, isWholeTextAllowed: true))) return null;
    for (final word in <String>[...negations, ...opposites.keys]) {
      if (_startsWithWord(text: rest, word: word, isWholeTextAllowed: true)) return word;
    }
    return null;
  }

  /// Whether [text] starts with [word] as a whole word, followed by a
  /// capital or a digit, or by nothing when [isWholeTextAllowed].
  static bool _startsWithWord({required String text, required String word, bool isWholeTextAllowed = false}) {
    if (!text.startsWith(word)) return false;
    if (text.length == word.length) return isWholeTextAllowed;
    return RegExp('[A-Z0-9]').hasMatch(text[word.length]);
  }
}
