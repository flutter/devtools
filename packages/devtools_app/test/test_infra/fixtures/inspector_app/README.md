<!--
Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
for details. All rights reserved. Use of this source code is governed by a
BSD-style license that can be found in the LICENSE file.
-->

# inspector_app

App for running DevTools integration tests for the Inspector panel.

## `main.dart`

Contains an app built with widgets from the test_infra/fixtures/custom_widgets
widget library which is used by the Inspector integration test to verify that
the implementation are displayed correctly in the widget tree.

## `overflow_errors.dart`

Contains an app which includes overflow errors which is used by the Inspector
integration test to verify that those errors are displayed correctly in the
widget tree.
