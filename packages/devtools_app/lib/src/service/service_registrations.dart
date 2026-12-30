// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/service_extensions.dart' as extensions;
import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_shared/devtools_shared.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/analytics/constants.dart' as gac;
import '../shared/constants.dart';

class RegisteredServiceDescription extends RegisteredService {
  const RegisteredServiceDescription._({
    required super.service,
    required super.title,
    this.icon,
    this.gaScreenName,
    this.gaItem,
  });

  final Widget? icon;
  final String? gaScreenName;
  final String? gaItem;
}

/// Hot reload service registered by Flutter Tools.
///
/// We call this service to perform hot reload.
const hotReload = RegisteredServiceDescription._(
  service: extensions.hotReloadServiceName,
  title: 'Hot Reload',
  icon: Icon(hotReloadIcon, size: actionsIconSize),
  gaScreenName: gac.devToolsMain,
  gaItem: gac.hotReload,
);

/// Hot restart service registered by Flutter Tools.
///
/// We call this service to perform a hot restart.
const hotRestart = RegisteredServiceDescription._(
  service: extensions.hotRestartServiceName,
  title: 'Hot Restart',
  icon: Icon(hotRestartIcon, size: actionsIconSize),
  gaScreenName: gac.devToolsMain,
  gaItem: gac.hotRestart,
);

RegisteredService get flutterMemoryInfo => flutterMemory;

const flutterListViews = '_flutter.listViews';

const displayRefreshRate = '_flutter.getDisplayRefreshRate';

String get flutterEngineEstimateRasterCache => flutterEngineRasterCache;

/// Dwds listens to events for recording end-to-end analytics.
const dwdsSendEvent = 'ext.dwds.sendEvent';

/// Service extension that returns whether or not the Impeller rendering engine
/// is being used (if false, the app is using SKIA).
const isImpellerEnabled = 'ext.ui.window.impellerEnabled';

/// Service extension to enable or disable semantics on the connected app.
const enableSemantics = 'ext.flutter.accessibility.enableSemantics';

/// Service extension to fetch the accessibility semantics tree and any accessibility issues.
const getIssuesAndSemanticsTree =
    'ext.flutter.accessibility.getIssuesAndSemanticsTree';

/// Service extension to dispose semantics on the connected app.
const disposeSemantics = 'ext.flutter.accessibility.disposeSemantics';

/// Service extension to override the view metrics of the connected app.
const viewMetricsOverride = 'ext.flutter.viewMetricsOverride';
