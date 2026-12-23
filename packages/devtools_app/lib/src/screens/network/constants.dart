// Copyright (c) 2024, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

enum NetworkEventKeys {
  log,
  version,
  creator,
  name,
  startedDateTime,
  entries,
  time,
  request,
  method,
  url,
  httpVersion,
  cookies,
  headers,
  queryString,
  postData,
  mimeType,
  text,
  headersSize,
  bodySize,
  response,
  status,
  statusText,
  content,
  size,
  redirectURL,
  cache,
  timings,
  blocked,
  dns,
  connect,
  send,
  wait,
  receive,
  ssl,
  connection,
  comment,
  value,
  uri,
  redirects,
  path,
  domain,
  expires,
  httpOnly,
  secure,
  reasonPhrase,
  encoding,
}

class NetworkEventDefaults {
  static const logVersion = '1.2';
  static const creatorName = 'devtools';
  static const httpVersion = 'HTTP/1.1';
  static const responseHttpVersion = 'http/2.0';
  static const blocked = -1;
  static const dns = -1;
  static const connect = -1;
  static const send = 1;
  static const receive = 1;
  static const ssl = -1;
}

class NetworkEventCustomFieldKeys {
  static const isolateId = '_isolateId';
  static const id = '_id';
  static const startTime = '_startTime';
  static const events = '_events';
}

enum NetworkEventCustomFieldRemappedKeys { isolateId, id, startTime, events }
