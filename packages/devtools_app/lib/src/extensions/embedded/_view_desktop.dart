// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:material_ui/material_ui.dart';

import 'controller.dart';

class EmbeddedExtension extends StatelessWidget {
  const EmbeddedExtension({
    super.key,
    required EmbeddedExtensionController controller,
  });

  @override
  Widget build(BuildContext context) {
    // TODO(kenz): if web view support for desktop is ever added, use that here.
    return const Center(
      child: Text(
        'Cannot display the DevTools extension.'
        ' IFrames are not supported on desktop platforms.',
      ),
    );
  }
}
