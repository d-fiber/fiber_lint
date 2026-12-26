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

/// The verbs that read or write entries, with the operation of a selection
/// each one becomes, as the naming rules suggest it: `find` is `get`,
/// `upsert` is `save`, `clear` is `delete`.
///
/// ```dart
/// operationVerbs['find']; // 'get'
/// operationVerbs.containsKey('upsert'); // true
/// ```
const Map<String, String> operationVerbs = <String, String>{
  'get': 'get',
  'find': 'get',
  'read': 'get',
  'fetch': 'get',
  'load': 'get',
  'lookup': 'get',
  'select': 'get',
  'query': 'get',
  'search': 'get',
  'stream': 'stream',
  'watch': 'stream',
  'listen': 'stream',
  'observe': 'stream',
  'delete': 'delete',
  'remove': 'delete',
  'clear': 'delete',
  'purge': 'delete',
  'drop': 'delete',
  'forget': 'delete',
  'save': 'save',
  'set': 'save',
  'put': 'save',
  'store': 'save',
  'write': 'save',
  'upsert': 'save',
  'insert': 'insert',
  'update': 'update',
  'merge': 'update',
  'count': 'count',
  'exists': 'exists',
};

/// The operation [verb] becomes, or [verb] itself when it is not one of
/// [operationVerbs].
///
/// ```dart
/// operationOf('upsert'); // 'save'
/// ```
String operationOf(String verb) => operationVerbs[verb] ?? verb;
