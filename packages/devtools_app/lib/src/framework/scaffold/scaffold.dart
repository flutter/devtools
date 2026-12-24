// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/shared.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../extensions/extension_screen.dart';
import '../../extensions/extension_settings.dart';
import '../../screens/debugger/debugger_screen.dart';
import '../../shared/analytics/prompt.dart';
import '../../shared/config_specific/drag_and_drop/drag_and_drop.dart';
import '../../shared/config_specific/import_export/import_export.dart';
import '../../shared/console/widgets/console_pane.dart';
import '../../shared/feature_flags.dart';
import '../../shared/framework/framework_controller.dart';
import '../../shared/framework/routing.dart';
import '../../shared/framework/screen.dart';
import '../../shared/globals.dart';
import '../../shared/managers/banner_messages.dart';
import '../../shared/primitives/query_parameters.dart';
import '../../shared/title.dart';
import '../../shared/ui/common_widgets.dart';
import '../../shared/ui/tab.dart';
import 'about_dialog.dart';
import 'app_bar.dart';
import 'bottom_pane.dart';
import 'report_feedback_button.dart';
import 'settings_dialog.dart';
import 'status_line.dart';

/// Scaffolding for a screen and navigation in the DevTools App.
///
/// This widget will host Screen widgets.
///
/// [DevToolsApp] defines the collections of [Screen]s to show in a scaffold
/// for different routes.
class DevToolsScaffold extends StatefulWidget {
  DevToolsScaffold({
    super.key,
    required this.screens,
    this.page,
    List<Widget>? actions,
    this.embedMode = EmbedMode.none,
  }) : actions = actions ?? (embedMode.embedded ? [] : defaultActions());

  DevToolsScaffold.withChild({
    Key? key,
    required Widget child,
    EmbedMode embedMode = EmbedMode.none,
    List<Widget>? actions,
  }) : this(
         key: key,
         screens: [SimpleScreen(child)],
         actions: actions,
         embedMode: embedMode,
       );

  /// Returns the list of ScaffoldAction widgets.
  static List<ScaffoldAction> defaultActions({
    Color? color,
    Screen? currentScreen,
    DevToolsQueryParams? queryParams,
  }) {
    queryParams ??= DevToolsQueryParams.load();
    // Whether DevTools is embedded in an IDE displaying extension(s).
    final isEmbeddedExtensionScreen =
        isEmbedded() &&
        (currentScreen is ExtensionScreen ||
            queryParams.hideAllExceptExtensions);
    // Show extension settings if extensions are enabled and not hidden, AND:
    // - DevTools is running standalone in the browser (!isEmbedded), OR
    // - DevTools is embedded in an IDE, but specifically showing an extension.
    final showExtensionSettings =
        FeatureFlags.devToolsExtensions.isEnabled &&
        !queryParams.hideExtensions &&
        (!isEmbedded() || isEmbeddedExtensionScreen);
    return [
      OpenSettingsAction(color: color),
      if (showExtensionSettings) ExtensionSettingsAction(color: color),
      ReportFeedbackButton(color: color),
      OpenAboutAction(color: color),
    ];
  }

  /// The padding around the content in the DevTools UI.
  EdgeInsets get appPadding => EdgeInsets.fromLTRB(
    horizontalPadding.left,
    isEmbedded() ? 2.0 : intermediateSpacing,
    horizontalPadding.right,
    isEmbedded() ? 2.0 : intermediateSpacing,
  );

  /// Horizontal padding around the content in the DevTools UI.
  static EdgeInsets get horizontalPadding => EdgeInsets.symmetric(
    horizontal: isEmbedded() ? densePadding : largeSpacing,
  );

  /// All of the [Screen]s that it's possible to navigate to from this Scaffold.
  final List<Screen> screens;

  /// The page being rendered.
  final String? page;

  /// The type of embedding for DevTools.
  ///
  /// This may result in rendering the DevTools without the top level tab bar.
  /// See [EmbedMode].
  final EmbedMode embedMode;

  /// Actions that it's possible to perform in this Scaffold.
  ///
  /// These will generally be `_RegisteredServiceExtensionButton`s.
  final List<Widget> actions;

  @override
  State<StatefulWidget> createState() => DevToolsScaffoldState();
}

class DevToolsScaffoldState extends State<DevToolsScaffold>
    with AutoDisposeMixin, TickerProviderStateMixin {
  /// A tag used for [Hero] widgets to keep the [AppBar] in the same place
  /// across route transitions.
  static const _appBarTag = 'DevTools AppBar';

  /// The controller for animating between tabs.
  ///
  /// This will be passed to both the [TabBar] and the [TabBarView] widgets to
  /// coordinate their animation when the tab selection changes.
  TabController? _tabController;

  Duration? _tabAnimationDuration;

  late Screen _currentScreen;

  late ImportController _importController;

  @override
  void initState() {
    super.initState();

    addAutoDisposeListener(devToolsTitle);

    addAutoDisposeListener(offlineDataController.showingOfflineData);
    autoDisposeStreamSubscription(
      frameworkController.onShowPageId.listen(_showPageById),
    );
  }

  @override
  void didUpdateWidget(DevToolsScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.screens.length != oldWidget.screens.length) {
      var newIndex = 0;
      // Stay on the current tab if possible when the collection of tabs changes.
      if (_tabController != null &&
          widget.screens.contains(oldWidget.screens[_tabController!.index])) {
        newIndex = widget.screens.indexOf(
          oldWidget.screens[_tabController!.index],
        );
      }
      // Create a new tab controller to reflect the changed tabs.
      _setupTabController(startingIndex: newIndex);
    } else if (widget.screens[_tabController!.index].screenId != widget.page) {
      // If the page changed (eg. the route was modified by pressing back in the
      // browser), animate to the new one.
      var newIndex = widget.page == null
          ? 0 // When there's no supplied page, we show the first one.
          : widget.screens.indexWhere((t) => t.screenId == widget.page);
      // Ensure the returned index is in range, otherwise set to 0.
      if (newIndex == -1) {
        newIndex = 0;
      }
      _tabController!.animateTo(newIndex);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final animationDuration = tabAnimationDuration(context);
    if (animationDuration != _tabAnimationDuration) {
      _tabAnimationDuration = animationDuration;
      final currentIndex = _tabController?.index;
      if (currentIndex == null) {
        _setupTabController();
      } else {
        // The animation setting changed, so create a new tab controller with
        // the new animation duration, staying on the current tab.
        _setupTabController(
          startingIndex: currentIndex,
          selectRequestedPage: false,
        );
      }
    }

    _importController = ImportController(_pushSnapshotScreenForImport);
    // This needs to be called at the scaffold level because we need an instance
    // of Notifications above this context.
    surveyService.maybeShowSurveyPrompt();
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  void _setupTabController({
    int startingIndex = 0,
    bool selectRequestedPage = true,
  }) {
    _tabController?.dispose();
    _tabController = TabController(
      initialIndex: startingIndex,
      length: widget.screens.length,
      animationDuration: _tabAnimationDuration,
      vsync: this,
    );

    if (selectRequestedPage && widget.page != null) {
      final initialIndex = widget.screens.indexWhere(
        (screen) => screen.screenId == widget.page,
      );
      if (initialIndex != -1) {
        _tabController!.index = initialIndex;
      }
    }

    _currentScreen = widget.screens[_tabController!.index];
    _tabController!.addListener(() {
      final screen = widget.screens[_tabController!.index];

      if (_currentScreen != screen) {
        setState(() {
          _currentScreen = screen;
        });

        // Send the page change info to the framework controller (it can then
        // send it on to the devtools server, if one is connected).
        frameworkController.notifyPageChange(
          PageChangeEvent(screen.screenId, widget.embedMode),
        );

        // Clear error count when navigating to a screen.
        serviceConnection.errorBadgeManager.clearErrorCount(screen.screenId);

        // Update routing with the change.
        WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
          final routerDelegate = DevToolsRouterDelegate.of(context);
          routerDelegate.navigateIfNotCurrent(screen.screenId);
        });
      }
    });

    // If we had no explicit page, we want to write one into the URL but
    // without triggering a navigation. Since we can't nagivate during a build
    // we have to wrap this in `Future.microtask`.
    if (widget.page == null && _currentScreen is! SimpleScreen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final routerDelegate = DevToolsRouterDelegate.of(context);
        Router.neglect(context, () {
          routerDelegate.navigateIfNotCurrent(
            _currentScreen.screenId,
            routerDelegate.currentConfiguration?.params.params,
            routerDelegate.currentConfiguration?.state,
          );
        });
      });
    }

    // Broadcast the initial page.
    frameworkController.notifyPageChange(
      PageChangeEvent(_currentScreen.screenId, widget.embedMode),
    );
  }

  /// Switch to the given page ID. This request usually comes from the server API
  /// for example if the user clicks the Inspector button in the IDE and DevTools
  /// is already open on the Memory page, it should transition to the Inspector page.
  void _showPageById(String pageId) {
    final existingTabIndex = _tabController!.index;

    final newIndex = widget.screens.indexWhere(
      (screen) => screen.screenId == pageId,
    );

    if (newIndex != -1 && newIndex != existingTabIndex) {
      DevToolsRouterDelegate.of(context).navigateIfNotCurrent(pageId);
    }
  }

  /// Pushes the snapshot screen for an offline import.
  void _pushSnapshotScreenForImport(String screenId) {
    final params = {DevToolsQueryParams.offlineScreenIdKey: screenId};
    final routerDelegate = DevToolsRouterDelegate.of(context);
    if (!offlineDataController.showingOfflineData.value) {
      routerDelegate.navigate(snapshotScreenId, params);
    } else {
      // If we are already in offline mode, we need to replace the existing page
      // so clicking Back does not go through all of the old snapshots.
      // Router.neglect will cause the router to ignore this change, so
      // dragging a new export into the browser will not result in a new
      // history entry.
      Router.neglect(
        context,
        () => routerDelegate.navigate(snapshotScreenId, params),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Build the screens for each tab and wrap them in the appropriate styling.
    final tabBodies = [
      for (final screen in widget.screens)
        Align(
          alignment: Alignment.topLeft,
          child: FocusScope(
            child: AnalyticsPrompt(child: BannerMessages(screen: screen)),
          ),
        ),
    ];

    final content = Stack(
      children: [
        TabBarView(
          physics: defaultTabBarViewPhysics,
          controller: _tabController,
          children: tabBodies,
        ),
        if (serviceConnection.serviceManager.connectedAppInitialized &&
            !serviceConnection
                .serviceManager
                .connectedApp!
                .isProfileBuildNow! &&
            !offlineDataController.showingOfflineData.value &&
            _currentScreen.showFloatingDebuggerControls)
          Container(
            alignment: Alignment.topCenter,
            child: const FloatingDebuggerControls(),
          ),
      ],
    );

    return Provider<ImportController>.value(
      value: _importController,
      builder: (context, _) {
        final isConnectedAppView =
            serviceConnection.serviceManager.connectedAppInitialized &&
            !offlineDataController.showingOfflineData.value;
        final showConsole =
            isConnectedAppView && _currentScreen.showConsole(widget.embedMode);
        final containsSingleSimpleScreen =
            widget.screens.length == 1 && widget.screens.first is SimpleScreen;
        final showAppBar =
            widget.embedMode == EmbedMode.none ||
            (widget.embedMode == EmbedMode.embedMany &&
                !containsSingleSimpleScreen);
        return DragAndDrop(
          handleDrop: _importController.importData,
          child: KeyboardShortcuts(
            keyboardShortcuts: _currentScreen.buildKeyboardShortcuts(context),
            child: Scaffold(
              appBar: showAppBar
                  ? PreferredSize(
                      preferredSize: const Size.fromHeight(
                        defaultToolbarHeight,
                      ),
                      // Place the AppBar inside of a Hero widget to keep it the same across
                      // route transitions.
                      child: Hero(
                        tag: _appBarTag,
                        child: DevToolsAppBar(
                          tabController: _tabController,
                          screens: widget.screens,
                          actions: widget.actions,
                        ),
                      ),
                    )
                  : null,
              body: OutlineDecoration.onlyTop(
                child: Padding(
                  padding: widget.appPadding,
                  child: showConsole
                      ? SplitPane(
                          axis: Axis.vertical,
                          initialFractions: const [0.8, 0.2],
                          splitters: const [
                            DefaultSplitter(
                              key: BottomPane.splitterKey,
                              isHorizontal: false,
                            ),
                          ],
                          children: [
                            content,
                            BottomPane(
                              screenId: _currentScreen.screenId,
                              tabs: const [ConsolePane()],
                            ),
                          ],
                        )
                      : content,
                ),
              ),
              bottomNavigationBar: StatusLine(
                currentScreen: _currentScreen,
                isEmbedded: widget.embedMode.embedded,
                isConnected:
                    serviceConnection
                        .serviceManager
                        .connectedState
                        .value
                        .connected &&
                    serviceConnection.serviceManager.connectedAppInitialized,
              ),
            ),
          ),
        );
      },
    );
  }
}

class KeyboardShortcuts extends StatefulWidget {
  const KeyboardShortcuts({
    super.key,
    required this.keyboardShortcuts,
    required this.child,
  });

  final ShortcutsConfiguration keyboardShortcuts;
  final Widget child;

  @override
  KeyboardShortcutsState createState() => KeyboardShortcutsState();
}

class KeyboardShortcutsState extends State<KeyboardShortcuts>
    with AutoDisposeMixin {
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode(debugLabel: 'keyboard-shortcuts');
    autoDisposeFocusNode(_focusNode);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.keyboardShortcuts.isEmpty) {
      return widget.child;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).requestFocus(_focusNode),
      child: FocusableActionDetector(
        shortcuts: widget.keyboardShortcuts.shortcuts,
        actions: widget.keyboardShortcuts.actions,
        autofocus: true,
        focusNode: _focusNode,
        child: widget.child,
      ),
    );
  }
}

class SimpleScreen extends Screen {
  SimpleScreen(this.child) : super(id, showFloatingDebuggerControls: false);

  static final id = ScreenMetaData.simple.id;

  final Widget child;

  @override
  Widget buildScreenBody(BuildContext context) {
    return child;
  }
}
