// Copyright (c) 2024, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

part of '../server_api.dart';

/// A namespace for preferences server request handlers.
extension _PreferencesApiHandler on Never {
  static shelf.Response getPreferenceValue<T>(
    ServerApi api,
    Map<String, String> queryParams,
    DevToolsUsage devToolsStore,
  ) {
    final missingRequiredParams = ServerApi._checkRequiredParameters(
      [PreferencesApi.preferenceKeyProperty],
      queryParams: queryParams,
      api: api,
      requestName: PreferencesApi.getPreferenceValue,
    );
    if (missingRequiredParams != null) return missingRequiredParams;

    return _StorageHandler.handleGetStorageValue<T>(
      api,
      devToolsStore,
      key: queryParams[PreferencesApi.preferenceKeyProperty]!,
    );
  }

  static shelf.Response setPreferenceValue<T>(
    ServerApi api,
    Map<String, String> queryParams,
    DevToolsUsage devToolsStore,
  ) {
    final missingRequiredParams = ServerApi._checkRequiredParameters(
      [PreferencesApi.preferenceKeyProperty, apiParameterValueKey],
      queryParams: queryParams,
      api: api,
      requestName: PreferencesApi.setPreferenceValue,
    );
    if (missingRequiredParams != null) return missingRequiredParams;

    return _StorageHandler.handleSetStorageValue<T>(
      api,
      devToolsStore,
      key: queryParams[PreferencesApi.preferenceKeyProperty]!,
      value: queryParams[apiParameterValueKey]! as T,
    );
  }
}
