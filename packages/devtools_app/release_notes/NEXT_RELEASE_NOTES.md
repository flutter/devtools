<!--
Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
for details. All rights reserved. Use of this source code is governed by a
BSD-style license that can be found in the LICENSE file.
-->
This is a draft for future release notes that are going to land on
[the Flutter website](https://docs.flutter.dev/tools/devtools/release-notes).

# DevTools 2.64.0 release notes

The 2.64.0 release of the Dart and Flutter DevTools
includes the following changes among other general improvements.
To learn more about DevTools, check out the
[DevTools overview](/tools/devtools).

## General updates

* Consolidated loopback host checking and improved web safety across shared utilities.
  [#10112](https://github.com/flutter/devtools/pull/10112)
* Restored support for connecting to non-loopback (proxied and remote) VM service URIs while keeping scheme validation and server-side SSRF protections.
  [#10126](https://github.com/flutter/devtools/pull/10126)

* Disabled service extension toggles, such as "Show Guidelines", while waiting
  for the connected app to respond, so repeated clicks no longer leave them out
  of sync with the app. [#3199](https://github.com/flutter/devtools/issues/3199)

## Inspector updates

TODO: Remove this section if there are not any updates.

## Performance updates

TODO: Remove this section if there are not any updates.

## CPU profiler updates

TODO: Remove this section if there are not any updates.

## Memory updates

TODO: Remove this section if there are not any updates.

## Debugger updates

TODO: Remove this section if there are not any updates.

## Network profiler updates

* Added copy buttons to the Headers and Cookies tabs of the request
  inspector, and made cookie values and image metadata selectable.
  [#10052](https://github.com/flutter/devtools/pull/10052)
* Fixed the `headersSize` reported in HAR exports for requests with
  multi-value headers.
  [#10052](https://github.com/flutter/devtools/pull/10052)

## Logging updates

TODO: Remove this section if there are not any updates.

## App size tool updates

TODO: Remove this section if there are not any updates.

## Deep links tool updates

TODO: Remove this section if there are not any updates.

## VS Code sidebar updates

TODO: Remove this section if there are not any updates.

## DevTools extension updates

TODO: Remove this section if there are not any updates.

## Advanced developer mode updates

TODO: Remove this section if there are not any updates.

## Full commit history

To find a complete list of changes in this release, check out the
[DevTools git log](https://github.com/flutter/devtools/tree/v2.64.0).
