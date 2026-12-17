// Copyright (c) 2024, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

part of 'preferences.dart';

class ExtensionsPreferencesController extends DisposableController
    with AutoDisposeControllerMixin {
  final showOnlyEnabledExtensions = ValueNotifier<bool>(false);

  static final _showOnlyEnabledExtensionsId =
      '${gac.DevToolsExtensionEvents.extensionScreenId}.'
      '${gac.DevToolsExtensionEvents.showOnlyEnabledExtensionsSetting.name}';

  @override
  Future<void> init() async {
    addAutoDisposeListener(showOnlyEnabledExtensions, () {
      safeUnawaited(
        storage.setValue(
          _showOnlyEnabledExtensionsId,
          showOnlyEnabledExtensions.value.toString(),
        ),
      );
      ga.select(
        gac.DevToolsExtensionEvents.extensionScreenId.name,
        gac.DevToolsExtensionEvents.showOnlyEnabledExtensionsSetting.name,
        value: showOnlyEnabledExtensions.value ? 1 : 0,
      );
    });
    showOnlyEnabledExtensions.value = await boolValueFromStorage(
      _showOnlyEnabledExtensionsId,
      defaultsTo: false,
    );
  }
}
