<!--
Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
for details. All rights reserved. Use of this source code is governed by a
BSD-style license that can be found in the LICENSE file.
-->
# package:foo

This is an example of a pure Dart package that has a DevTools extension shipped with it.
See the `extension/devtools` directory. There you will find the two requirements
for the parent package that is providing a DevTools extension:
1. A `config.yaml` file that contains metadata DevTools needs to load the extension.
2. The `build` directory, which contains the pre-compiled build output of the
extension Flutter web app (see `dart_foo/packages/dart_foo_devtools_extension`).
