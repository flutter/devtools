// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../shared/analytics/analytics.dart' as ga;
import '../../shared/analytics/constants.dart' as gac;
import '../../shared/globals.dart';
import '../../shared/ui/common_widgets.dart';
import '../../shared/utils/utils.dart';

/// Button that, when clicked, will open the DevTools issue tracker in the
/// browser.
class ReportFeedbackButton extends ScaffoldAction {
  ReportFeedbackButton({super.key, super.color})
    : super(
        icon: Icons.bug_report_outlined,
        tooltip: 'Report feedback',
        onPressed: (_) {
          ga.select(gac.devToolsMain, gac.feedbackButton);
          unawaited(
            launchUrlWithErrorHandling(
              devToolsEnvironmentParameters.issueTrackerLink().url,
            ),
          );
        },
      );
}
