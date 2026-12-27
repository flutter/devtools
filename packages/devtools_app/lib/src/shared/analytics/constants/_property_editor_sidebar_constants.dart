// Copyright (c) 2024, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

part of '../constants.dart';

/// A namespace for Property Editor analytics.
extension PropertyEditorSidebar on Never {
  /// Analytics id to track events that come from the DTD editor sidebar.
  static String get id => 'propertyEditorSidebar';

  /// Analytics id for opening the documentation.
  static String get documentationLink => 'propertyEditorDocumentation';

  /// Analytics event that is sent when the property editor is updated with new
  /// properties.
  static String widgetPropertiesUpdate({String? name}) =>
      'widgetPropertiesUpdate${name != null ? '-$name' : ''}';

  /// Analytics event for an edit request.
  static String applyEditRequest({
    required String argName,
    required String argType,
  }) => 'applyEditRequest-$argType-$argName';

  /// Analytics event for a "Wrap with" refactor request.
  static String applyWrapWithRefactorRequest({required String refactorName}) =>
      'wrapWithRefactor-$refactorName';

  /// Analytics event on completion of an edit.
  static String applyEditComplete({
    required String argName,
    required String argType,
    bool succeeded = true,
  }) => 'applyEdit${succeeded ? 'Success' : 'Failure'}-$argType-$argName';
}
