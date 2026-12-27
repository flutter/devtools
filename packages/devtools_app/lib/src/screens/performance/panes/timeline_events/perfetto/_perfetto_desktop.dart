// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:material_ui/material_ui.dart';

import 'perfetto_controller.dart';

class Perfetto extends StatelessWidget {
  const Perfetto({super.key, required PerfettoController perfettoController});

  @override
  Widget build(BuildContext context) {
    // TODO(kenz): consider showing the legacy trace viewer for desktop
    // platforms, or build a desktop only impl of embedding Perfetto if web view
    // support for desktop is ever added.
    return const Center(
      child: Text(
        'Cannot display the Perfetto trace viewer. IFrames are not supported on'
        ' desktop platforms.',
      ),
    );
  }
}
