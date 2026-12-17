// Copyright (c) 2021, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

export 'autocomplete_export.dart';

// This lint gets in the way of testing autocomplete.
// ignore_for_file: unused_element
int _privateFieldInOtherLibrary = 2;

int publicFieldInOtherLibrary = 3;
void _privateMethodOtherLibrary() {}
void publicMethodOtherLibrary() {}
