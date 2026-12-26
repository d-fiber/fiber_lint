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

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

/// The name of the method that sets an object up.
const String initializeName = 'initialize';

/// The name of the flag that says an object is set up.
const String isInitializedName = 'isInitialized';

/// The class of fiber_observable that holds a value that changes.
const String _observable = 'Observable';

/// Whether [element] declares a method named `initialize`, static or not:
/// a class set up after it is built, as the naming rules read it.
///
/// ```dart
/// if (declaresInitialize(element)) rule.reportAtToken(close.name);
/// ```
bool declaresInitialize(InterfaceElement? element) => element?.getMethod(initializeName) != null;

/// Whether [type] is `Observable<bool>`, or a type that is one, as
/// `ObservableBoolean`.
///
/// ```dart
/// if (isObservableBoolean(getter.returnType)) return;
/// ```
bool isObservableBoolean(DartType? type) {
  if (type is! InterfaceType) return false;
  return <InterfaceType>[type, ...type.element.allSupertypes].any(
    (candidate) =>
        candidate.element.name == _observable &&
        candidate.typeArguments.length == 1 &&
        candidate.typeArguments.first.isDartCoreBool,
  );
}

/// The value of [type] once awaited: `T` for `Future<T>` and `FutureOr<T>`,
/// [type] itself otherwise.
///
/// ```dart
/// final value = awaitedType(method.returnType);
/// ```
DartType awaitedType(DartType type) {
  if (type is InterfaceType && (type.isDartAsyncFuture || type.isDartAsyncFutureOr)) return type.typeArguments.first;
  return type;
}
