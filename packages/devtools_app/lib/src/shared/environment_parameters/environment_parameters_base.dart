// Copyright (c) 2021, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:material_ui/material_ui.dart';

import '../../screens/debugger/codeview.dart';
import '../diagnostics/inspector_service.dart';
import '../ui/common_widgets.dart';

abstract class DevToolsEnvironmentParameters {
  List<ScriptPopupMenuOption> buildExtraDebuggerScriptPopupMenuOptions();

  GaLink issueTrackerLink({String? additionalInfo, String? issueTitle});

  String? username();

  String loadingAppSizeDataMessage();

  InspectorServiceBase? inspectorServiceProvider();

  GaLink? enableSourceMapsLink();

  String get perfettoIndexLocation;

  String? chrome115BreakpointBug();

  List<TextSpan>? recommendedDebuggers(
    BuildContext context, {
    required bool isFlutterApp,
  });
}
