// Copyright (c) 2021, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/ui.dart';
import 'package:material_ui/material_ui.dart';

import '../analytics/analytics.dart' as ga;

const _tabHeight = 46.0;
const _textAndIconTabHeight = 72.0;

typedef TabAndView = ({DevToolsTab tab, Widget tabView});

/// The duration of the animation when switching between tabs.
///
/// Tab changes are not animated when the user has asked for less motion, for
/// example with the `prefers-reduced-motion` setting of the browser or the
/// operating system.
Duration tabAnimationDuration(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : kTabScrollDuration;

class DevToolsTab extends Tab {
  /// Creates a material design [TabBar] tab styled for DevTools.
  ///
  /// The only difference is this tab makes more of an effort to reflect
  /// changes in font and icon sizes.
  DevToolsTab._({
    required Key super.key,
    super.text,
    Icon? super.icon,
    required this.gaId,
    this.trailing,
    super.child,
  }) : assert(text != null || child != null || icon != null),
       assert(text == null || child == null),
       super(height: calculateHeight(icon, text, child));

  factory DevToolsTab.create({
    Key? key,
    required String tabName,
    required String gaPrefix,
    Widget? trailing,
  }) {
    return DevToolsTab._(
      key: key ?? ValueKey<String>(tabName),
      gaId: '${gaPrefix}_$tabName',
      trailing: trailing,
      child: Text(tabName, overflow: TextOverflow.ellipsis),
    );
  }

  static double calculateHeight(Icon? icon, String? text, Widget? child) {
    return icon == null || (text == null && child == null)
        ? _tabHeight
        : _textAndIconTabHeight;
  }

  /// Tab id for google analytics.
  final String gaId;

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle(
      style: Theme.of(context).textTheme.titleMedium!,
      child: super.build(context),
    );
  }
}

/// A combined [TabBar] and [TabBarView] implementation that tracks tab changes
/// to our analytics.
///
/// To avoid unnecessary analytics events, ensure [analyticsSessionIdentifier] represents
/// the object being shown in the [AnalyticsTabbedView]. If the data in that
/// object is being updated then it is expected that the
/// [analyticsSessionIdentifier] remains the same. If a new object is being
/// shown, it is expected that the [analyticsSessionIdentifier] has a unique
/// value. This ensures that data being refreshed, or widget tree rebuilds don't
/// send spurious analytics events.
class AnalyticsTabbedView extends StatefulWidget {
  const AnalyticsTabbedView({
    super.key,
    required this.tabs,
    required this.gaScreen,
    this.sendAnalytics = true,
    this.onTabChanged,
    this.initialSelectedIndex,
    this.analyticsSessionIdentifier,
    this.staticSingleTab = false,
    this.trailingWidgets = const [],
  });

  final List<TabAndView> tabs;

  final String gaScreen;

  /// Shared trailing widgets shown on the right side of the tab bar for every
  /// tab.
  ///
  /// Per-tab trailings from `DevToolsTab.trailing` are shown separately for the
  /// currently selected tab.
  final List<Widget> trailingWidgets;

  final int? initialSelectedIndex;

  /// A value that represents the data object being presented by
  /// [AnalyticsTabbedView].
  ///
  /// This value should represent the object being shown in the
  /// [AnalyticsTabbedView]. If the data in that object is being updated then it
  /// is expected that the [analyticsSessionIdentifier] remains the same. If a
  /// new object is being shown, it is expected that the
  /// [analyticsSessionIdentifier] has a unique value. This ensures that data
  /// being refreshed, or widget tree rebuilds don't send spurious analytics
  /// events.
  final String? analyticsSessionIdentifier;

  /// When there is only a single tab, whether to display that tab as a static
  /// title instead of in a [TabBar].
  final bool staticSingleTab;

  /// Whether to send analytics events to GA.
  ///
  /// Only set this to false if [AnalyticsTabbedView] is being used for
  /// experimental code we do not want to send GA events for yet.
  final bool sendAnalytics;

  final void Function(int)? onTabChanged;

  @override
  State<AnalyticsTabbedView> createState() => _AnalyticsTabbedViewState();
}

class _AnalyticsTabbedViewState extends State<AnalyticsTabbedView>
    with TickerProviderStateMixin {
  TabController? _tabController;

  Duration? _tabAnimationDuration;

  int _currentTabControllerIndex = 0;

  void _initTabController({
    required bool isNewSession,
    bool keepSelectedTab = false,
  }) {
    _tabController?.removeListener(_onTabChanged);
    _tabController?.dispose();

    _tabController = TabController(
      length: widget.tabs.length,
      animationDuration: _tabAnimationDuration,
      vsync: this,
    );

    final initialIndex = widget.initialSelectedIndex;
    if (initialIndex != null && !keepSelectedTab) {
      _currentTabControllerIndex = initialIndex;
    }
    if (_currentTabControllerIndex >= _tabController!.length) {
      _currentTabControllerIndex = 0;
    }
    _tabController!
      ..index = _currentTabControllerIndex
      ..addListener(_onTabChanged);

    // Record a selection for the visible tab, if this is a new session being
    // initialized.
    if (widget.sendAnalytics && isNewSession) {
      ga.select(
        widget.gaScreen,
        widget.tabs[_currentTabControllerIndex].tab.gaId,
        nonInteraction: true,
      );
    }
  }

  void _onTabChanged() {
    final newIndex = _tabController!.index;
    if (_currentTabControllerIndex != newIndex) {
      setState(() {
        _currentTabControllerIndex = newIndex;
        widget.onTabChanged?.call(newIndex);
      });
      if (widget.sendAnalytics) {
        ga.select(
          widget.gaScreen,
          widget.tabs[_currentTabControllerIndex].tab.gaId,
        );
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animationDuration = tabAnimationDuration(context);
    if (animationDuration != _tabAnimationDuration) {
      final isFirstInit = _tabController == null;
      _tabAnimationDuration = animationDuration;
      _initTabController(
        isNewSession: isFirstInit,
        keepSelectedTab: !isFirstInit,
      );
    }
  }

  @override
  void didUpdateWidget(AnalyticsTabbedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabs != widget.tabs ||
        oldWidget.gaScreen != widget.gaScreen) {
      final isNewSession =
          oldWidget.analyticsSessionIdentifier !=
              widget.analyticsSessionIdentifier &&
          widget.analyticsSessionIdentifier != null;
      _initTabController(isNewSession: isNewSession);
    }
  }

  @override
  void dispose() {
    _tabController?.removeListener(_onTabChanged);
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabBar = OutlineDecoration.onlyBottom(
      child: SizedBox(
        height: defaultHeaderHeight,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _AnalyticsTabBar(
              tabs: widget.tabs.map((t) => t.tab).toList(),
              tabController: _tabController,
              staticSingleTab: widget.staticSingleTab,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?widget.tabs[_currentTabControllerIndex].tab.trailing,
                ...widget.trailingWidgets,
              ],
            ),
          ],
        ),
      ),
    );

    return RoundedOutlinedBorder(
      clip: true,
      child: Column(
        children: [
          tabBar,
          Expanded(
            child: TabBarView(
              physics: defaultTabBarViewPhysics,
              controller: _tabController,
              children: widget.tabs.map((t) => t.tabView).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

/// A [TabBar] used by [AnalyticsTabbedView].
///
/// When there is only a single tab and [staticSingleTab] is true, this tab bar
/// will be displayed as a static title.
class _AnalyticsTabBar extends StatelessWidget {
  const _AnalyticsTabBar({
    required this.tabs,
    required this.tabController,
    required this.staticSingleTab,
  });

  static const _tabPadding = 14.0;

  final List<DevToolsTab> tabs;
  final TabController? tabController;
  final bool staticSingleTab;

  @override
  Widget build(BuildContext context) => (staticSingleTab && tabs.length == 1)
      ? Padding(
          padding: const EdgeInsets.symmetric(horizontal: _tabPadding),
          child: tabs.first,
        )
      : TabBar(
          labelColor: Theme.of(context).colorScheme.onSurface,
          controller: tabController,
          tabs: tabs,
          isScrollable: true,
        );
}
