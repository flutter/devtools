// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('enum index ordering mixin', () {
    expect(Size.xs < Size.s, isTrue);
    expect(Size.xs <= Size.s, isTrue);
    expect(Size.xs > Size.s, isFalse);
    expect(Size.xs >= Size.s, isFalse);

    expect(Size.xl < Size.m, isFalse);
    expect(Size.xl <= Size.m, isFalse);
    expect(Size.xl > Size.m, isTrue);
    expect(Size.xl >= Size.m, isTrue);
  });
}

enum Size with EnumIndexOrdering { xs, s, m, xl }
