// Copyright (c) 2020, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

part of 'server.dart';

Future<DevToolsJsonFile?> requestBaseAppSizeFile(String path) {
  return requestFile(
    api: AppSizeApi.getBaseAppSizeFile,
    fileKey: AppSizeApi.baseAppSizeFilePropertyName,
    filePath: path,
  );
}

Future<DevToolsJsonFile?> requestTestAppSizeFile(String path) {
  return requestFile(
    api: AppSizeApi.getTestAppSizeFile,
    fileKey: AppSizeApi.testAppSizeFilePropertyName,
    filePath: path,
  );
}
