// Copyright (c) 2024, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

part of '../server_api.dart';

/// A namespace for local storage request handlers.
extension _StorageHandler on Never {
  static shelf.Response handleGetStorageValue<T>(
    ServerApi api,
    DevToolsUsage devToolsStore, {
    required String key,
    T? defaultValue,
  }) {
    final T? value = (devToolsStore.properties[key] as T?) ?? defaultValue;
    return ServerApi._encodeResponse(value, api: api);
  }

  static shelf.Response handleSetStorageValue<T>(
    ServerApi api,
    DevToolsUsage devToolsStore, {
    required String key,
    required T value,
  }) {
    devToolsStore.properties[key] = value;
    return ServerApi._encodeResponse(devToolsStore.properties[key], api: api);
  }
}
