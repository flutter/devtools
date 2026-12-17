// Copyright (c) 2024, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

part of '../server_api.dart';

/// A namespace for Dart Tooling Daemon (DTD) server request handlers.
extension _DtdApiHandler on Never {
  static shelf.Response handleGetDtdUri(ServerApi api, DtdInfo? dtd) {
    return ServerApi._encodeResponse({
      // Always provide the exposed URI to callers of the web API.
      DtdApi.uriPropertyName: dtd?.exposedUri.toString(),
    }, api: api);
  }
}
