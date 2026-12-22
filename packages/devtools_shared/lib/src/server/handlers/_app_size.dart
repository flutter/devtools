// Copyright (c) 2024, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

part of '../server_api.dart';

/// A namespace for app size server request handlers.
extension _AppSizeHandler on Never {
  static shelf.Response getBaseAppSizeFile(
    ServerApi api,
    Map<String, String> queryParams,
  ) {
    final missingRequiredParams = ServerApi._checkRequiredParameters(
      [AppSizeApi.baseAppSizeFilePropertyName],
      queryParams: queryParams,
      api: api,
      requestName: AppSizeApi.getBaseAppSizeFile,
    );
    if (missingRequiredParams != null) return missingRequiredParams;

    final filePath = queryParams[AppSizeApi.baseAppSizeFilePropertyName]!;
    final fileJson = fileSystem.devToolsFileAsJson(filePath);
    if (fileJson == null) {
      return api.badRequest('No JSON file available at $filePath.');
    }
    return api.success(fileJson);
  }

  static shelf.Response getTestAppSizeFile(
    ServerApi api,
    Map<String, String> queryParams,
  ) {
    final missingRequiredParams = ServerApi._checkRequiredParameters(
      [AppSizeApi.testAppSizeFilePropertyName],
      queryParams: queryParams,
      api: api,
      requestName: AppSizeApi.getTestAppSizeFile,
    );
    if (missingRequiredParams != null) return missingRequiredParams;

    final filePath = queryParams[AppSizeApi.testAppSizeFilePropertyName]!;
    final fileJson = fileSystem.devToolsFileAsJson(filePath);
    if (fileJson == null) {
      return api.badRequest('No JSON file available at $filePath.');
    }
    return api.success(fileJson);
  }
}
