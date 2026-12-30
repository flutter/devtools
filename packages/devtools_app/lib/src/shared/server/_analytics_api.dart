// Copyright (c) 2020, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

part of 'server.dart';

/// Requests the Flutter client id from the Flutter store file ~\.flutter.
///
/// If an empty String is returned, this means that Flutter Tool has never been
/// run.
Future<String> flutterGAClientID() async {
  // Default empty string, Flutter tool never ran.
  String clientId = '';

  if (isDevToolsServerAvailable) {
    final resp = await request(apiGetFlutterGAClientId);
    if (resp?.statusOk ?? false) {
      clientId = json.decode(resp!.body);
      if (clientId.isEmpty) {
        _log.warning('$apiGetFlutterGAClientId is empty');
      }
    } else {
      logWarning(resp, apiGetFlutterGAClientId);
    }
  }

  return clientId;
}
