// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:material_ui/material_ui.dart';
import 'package:stager/stager.dart';

/// To run:
/// flutter run -t test/scenes/hello.stager_app.g.dart -d macos
class HelloScene extends Scene {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(home: Card(child: Text('Hello, I am $title.')));
  }

  @override
  Future<void> setUp() async {}

  @override
  String get title => '$runtimeType';
}
