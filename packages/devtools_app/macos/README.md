<!--
Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
for details. All rights reserved. Use of this source code is governed by a
BSD-style license that can be found in the LICENSE file.
-->
If macos configuration needs to be regenerated, after regeneration
apply updates to avoide bug like
https://github.com/flutter/devtools/issues/5189

1. Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme:

set `buildConfiguration` to `Release`

2. Runner/DebugProfile.entitlements,
Runner/Release.entitlements:

set `com.apple.security.app-sandbox` to false.
