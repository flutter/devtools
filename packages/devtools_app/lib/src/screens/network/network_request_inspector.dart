// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/analytics/constants.dart' as gac;
import '../../shared/globals.dart';
import '../../shared/http/http_request_data.dart';
import '../../shared/ui/tab.dart';
import 'network_controller.dart';
import 'network_model.dart';
import 'network_request_inspector_views.dart';

/// A [Widget] which displays information about a network request.
class NetworkRequestInspector extends StatelessWidget {
  const NetworkRequestInspector({super.key});

  static const _overviewTabTitle = 'Overview';
  static const _framesTabTitle = 'Frames';
  static const _headersTabTitle = 'Headers';
  static const _requestTabTitle = 'Request';
  static const _responseTabTitle = 'Response';
  static const _cookiesTabTitle = 'Cookies';

  NetworkController get controller =>
      screenControllers.lookup<NetworkController>();

  DevToolsTab _buildTab({required String tabName, Widget? trailing}) {
    return DevToolsTab.create(
      tabName: tabName,
      gaPrefix: 'requestInspectorTab',
      trailing: trailing,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<NetworkRequest?>(
      valueListenable: controller.selectedRequest,
      builder: (context, data, _) {
        return data == null
            ? RoundedOutlinedBorder(
                child: Center(
                  child: Text(
                    'No request selected',
                    style: Theme.of(context).regularTextStyle,
                  ),
                ),
              )
            : ListenableBuilder(
                listenable: data,
                builder: (context, _) {
                  return AnalyticsTabbedView(
                    analyticsSessionIdentifier: data.id,
                    tabs: _generateTabs(data),
                    gaScreen: gac.network,
                  );
                },
              );
      },
    );
  }

  List<({DevToolsTab tab, Widget tabView})> _generateTabs(NetworkRequest data) {
    final tabs = [
      (
        tab: _buildTab(tabName: NetworkRequestInspector._overviewTabTitle),
        tabView: NetworkRequestOverviewView(data),
      ),
      if (data is WebSocket)
        (
          tab: _buildTab(tabName: NetworkRequestInspector._framesTabTitle),
          tabView: WebSocketFramesView(data),
        ),
      if (data is DartIOHttpRequestData) ...[
        (
          tab: _buildTab(
            tabName: NetworkRequestInspector._headersTabTitle,
            trailing: HttpViewTrailingCopyButton(
              data,
              HttpRequestHeadersView.copyText,
            ),
          ),
          tabView: HttpRequestHeadersView(data),
        ),
        if (data.requestBody != null)
          (
            tab: _buildTab(
              tabName: NetworkRequestInspector._requestTabTitle,
              trailing: HttpViewTrailingCopyButton(
                data,
                (data) => data.requestBody,
              ),
            ),
            tabView: HttpRequestView(data),
          ),
        if (data.responseBody != null)
          (
            tab: _buildTab(
              tabName: NetworkRequestInspector._responseTabTitle,
              trailing: Row(
                children: [
                  HttpResponseTrailingDropDown(
                    data,
                    currentResponseViewType: controller.currentResponseViewType,
                    onChanged: (value) =>
                        controller.setResponseViewType = value,
                  ),
                  HttpViewTrailingCopyButton(data, (data) => data.responseBody),
                ],
              ),
            ),
            tabView: HttpResponseView(
              data,
              currentResponseViewType: controller.currentResponseViewType,
            ),
          ),
        if (data.hasCookies)
          (
            tab: _buildTab(
              tabName: NetworkRequestInspector._cookiesTabTitle,
              trailing: HttpViewTrailingCopyButton(
                data,
                HttpRequestCookiesView.copyText,
              ),
            ),
            tabView: HttpRequestCookiesView(data),
          ),
      ],
    ];
    return tabs
        .map(
          (t) => (
            tab: t.tab,
            tabView: OutlineDecoration.onlyTop(child: t.tabView),
          ),
        )
        .toList();
  }
}
