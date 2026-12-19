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

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';

/// Whether a class is the implementation of a service: marked `@Service()`,
/// or extending `ServiceImpl`.
///
/// Another rule orders the members of such a class, with a field below its
/// constructor, so a rule about the order of members leaves it alone:
///
/// ```dart
/// if (ServiceClass.isImplementation(node.parent?.parent)) return;
/// ```
// ignore: avoid_classes_with_only_static_members
abstract final class ServiceClass {
  /// The package that declares `@Service` and `ServiceImpl` for the apps.
  static const String fiberServices = 'fiber_services';

  /// The package that declares them for the services of the web projects.
  static const String fiberWebServices = 'fiber_web_services';

  /// Whether [node] is a class marked `@Service()` or extending
  /// `ServiceImpl`.
  static bool isImplementation(AstNode? node) {
    if (node is! ClassDeclaration) return false;
    final isAnnotated = node.metadata.any((annotation) {
      final annotated = annotation.element;
      final type = annotated is ConstructorElement ? annotated.enclosingElement : annotated;
      return type?.name == 'Service' && _isFromFiberServices(type);
    });
    if (isAnnotated) return true;
    final element = node.declaredFragment?.element;
    return element != null &&
        element.allSupertypes.any((type) => type.element.name == 'ServiceImpl' && _isFromFiberServices(type.element));
  }

  static bool _isFromFiberServices(Element? element) {
    final uri = element?.library?.uri;
    return uri != null &&
        uri.isScheme('package') &&
        (uri.pathSegments.first == fiberServices || uri.pathSegments.first == fiberWebServices);
  }
}
