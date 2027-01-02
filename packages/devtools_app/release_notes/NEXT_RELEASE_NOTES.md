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
* Fixed an issue where exiting offline mode did not return to the previous screen.
  [#10102](https://github.com/flutter/devtools/pull/10102)
* Restored support for connecting to non-loopback (proxied and remote) VM service URIs while keeping scheme validation and server-side SSRF protections.
  [#10126](https://github.com/flutter/devtools/pull/10126)

* Fixed an issue where Dart and Flutter web apps compiled with WebAssembly
  (Wasm) or modern web libraries (such as `package:web`) were not recognized as
  web applications. [#10045](https://github.com/flutter/devtools/pull/10045)
* Added support for the italic, underline, strikethrough, and overline ANSI
  text styles in the Debugger console and the Logging view.
  [#10142](https://github.com/flutter/devtools/pull/10142)

## Inspector updates

* Added a dropdown to the Inspector toolbar for overriding the target
  platform of the connected app. [#10061](https://github.com/flutter/devtools/pull/10061)

## Performance updates

* Fixed the Performance page loading forever when the connected app uses a
  timeline recorder that DevTools cannot read from, such as systrace.
  [#10054](https://github.com/flutter/devtools/pull/10054)

## CPU profiler updates

TODO: Remove this section if there are not any updates.

## Memory updates

* Fixed the Memory screen loading forever after clicking "Review recent data
  (offline)" when the app disconnects.
  [#10115](https://github.com/flutter/devtools/pull/10115)
* Clarified that Diff Snapshots size columns (Allocated, Freed, Delta, Persisted)
  show memory for that class row, not a running total of the table.
  [#8837](https://github.com/flutter/devtools/issues/8837)

## Debugger updates

* Fixed an issue where String variables showed an expand arrow (`>`) in the
  variables tree even though they cannot be expanded.
  [#5377](https://github.com/flutter/devtools/issues/5377)
* Improved the visibility of breakpoints by making them larger and red in
  the code view and the breakpoints list.
  [#10121](https://github.com/flutter/devtools/pull/10121)
* Fixed the "Open file" search hiding the file name of long paths, by
  clipping the start of the path instead of the end.
  [#10124](https://github.com/flutter/devtools/pull/10124)
* Fixed an issue where selecting a script without source (for example,
  a Dart SDK library while debugging a Flutter test) reported a
  "Failed to parse" error instead of a user-facing message.
  [#TODO](https://github.com/flutter/devtools/pull/TODO)

## Network profiler updates

* Added copy buttons to the Headers and Cookies tabs of the request
  inspector, and made cookie values and image metadata selectable.
  [#10052](https://github.com/flutter/devtools/pull/10052)
* Fixed the `headersSize` reported in HAR exports for requests with
  multi-value headers.
  [#10052](https://github.com/flutter/devtools/pull/10052)
* Fixed the HttpOnly and Secure columns of the Cookies tab, which showed a
  check mark for cookies that did not have those flags set.
  [#10053](https://github.com/flutter/devtools/pull/10053)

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
