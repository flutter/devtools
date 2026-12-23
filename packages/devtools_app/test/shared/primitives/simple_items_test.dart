// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/src/shared/primitives/simple_items.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test_infra/utils/test_utils.dart';

void main() {
  for (final link in DocLinks.values) {
    test(
      '$link is not broken',
      () async {
        final content = await loadPageHtmlContent(link.value);
        final hash = link.hash;
        if (hash != null) {
          expect(content, contains('href="#$hash"'));
        }
      },
      // This test hits the network, which is a violation of Flutter customer
      // tests policy: https://github.com/flutter/tests?tab=readme-ov-file#adding-more-tests.
      tags: skipForCustomerTestsTag,
    );
  }
}
