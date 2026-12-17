// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/devtools_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vm_service/vm_service.dart';

class FakeObjectInspectorViewController extends Fake
    implements ObjectInspectorViewController {
  @override
  final classHierarchyController = ClassHierarchyExplorerController();

  @override
  Future<void> findAndSelectNodeForObject(ObjRef obj) async {}
}
