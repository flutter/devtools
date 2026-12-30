// Copyright (c) 2021, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

// This lint gets in the way of testing.
// ignore_for_file: unused_element

void somePublicExportedMethod() {}
void _somePrivateExportedMethod() {}
int exportedField = 3;
int _privateExportedField = 10;

class ExportedClass {}

class _PrivateExportedClass {}
