import '../widgets/device_center.dart';
import '../widgets/center_label.dart';
import '../../utils/multi_window_manager.dart';
import 'connection_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/desktop_home_page.dart';
import 'package:flutter_hbb/desktop/pages/desktop_setting_page.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';
// import 'package:flutter/services.dart';

import '../../common/shared_state.dart';

class DesktopTabPage extends StatefulWidget {
  const DesktopTabPage({Key? key}) : super(key: key);

  @override
  State<DesktopTabPage> createState() => _DesktopTabPageState();

  static void onAddSetting(
      {SettingsTabKey initialPage = SettingsTabKey.general}) {
    try {
      DesktopTabController tabController = Get.find<DesktopTabController>();
      tabController.add(TabInfo(
          key: kTabLabelSettingPage,
          label: kTabLabelSettingPage,
          selectedIcon: Icons.build_sharp,
          unselectedIcon: Icons.build_outlined,
          page: DesktopSettingPage(
            key: const ValueKey(kTabLabelSettingPage),
            initialTabkey: initialPage,
          )));
    } catch (e) {
      debugPrintStack(label: '$e');
    }
  }
}

class _DesktopTabPageState extends State<DesktopTabPage> {
  final tabController = DesktopTabController(tabType: DesktopTabType.main);

  _DesktopTabPageState() {
    RemoteCountState.init();
    Get.put<DesktopTabController>(tabController);
    tabController.add(TabInfo(
        key: kTabLabelHomePage,
        label: kTabLabelHomePage,
        selectedIcon: Icons.home_sharp,
        unselectedIcon: Icons.home_outlined,
        closable: false,
        page: DesktopHomePage(
          key: const ValueKey(kTabLabelHomePage),
        )));
    if (bind.isIncomingOnly()) {
      tabController.onSelected = (key) {
        if (key == kTabLabelHomePage) {
          windowManager.setSize(getIncomingOnlyHomeSize());
          setResizable(false);
        } else {
          windowManager.setSize(getIncomingOnlySettingsSize());
          setResizable(true);
        }
      };
    }
  }

  @override
  void initState() {
    super.initState();
    // HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  /*
  bool _handleKeyEvent(KeyEvent event) {
    if (!mouseIn && event is KeyDownEvent) {
      print('key down: ${event.logicalKey}');
      shouldBeBlocked(_block, canBeBlocked);
    }
    return false; // allow it to propagate
  }
  */

  @override
  void dispose() {
    // HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    Get.delete<DesktopTabController>();

    super.dispose();
  }

  final _hiddenTabs = <String>[].obs;

  Widget _navigation(BuildContext context) {
    Widget item(
        CenterGlyph icon, String label, bool selected, VoidCallback onTap) {
      final color =
          selected ? context.selectedInk : context.tone(0xffa1b3c3, 0xff576f81);
      final radius = BorderRadius.circular(13);
      return Material(
          color: selected
              ? context.tone(0xff1a3937, 0xffdcf4ee)
              : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: SizedBox(
                  width: 60,
                  height: 62,
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        icon.icon(size: 23, color: color),
                        const SizedBox(height: 6),
                        Text(label,
                            style: TextStyle(color: color, fontSize: 12)),
                      ]))));
    }

    return Obx(() {
      final home = tabController.state.value.selected == 0;
      return SizedBox(
          width: MediaQuery.sizeOf(context).width <= 870 ? 71 : 85,
          child: Column(children: [
            const SizedBox(height: 20),
            item(CenterGlyph.desk, centerLabel('设备', 'Devices'), home,
                () => tabController.jumpToByKey(kTabLabelHomePage)),
            const Spacer(),
            if (!bind.isDisableSettings()) ...[
              item(CenterGlyph.gear, translate('Settings'), !home,
                  DesktopTabPage.onAddSetting),
              if (!bind.isDisableAccount())
                Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Material(
                        shape: const CircleBorder(),
                        color: context.tone(0xff25433f, 0xffdcf4ee),
                        child: IconButton(
                            tooltip: translate('Account'),
                            constraints: const BoxConstraints.tightFor(
                                width: 36, height: 36),
                            icon: CenterGlyph.user.icon(
                                size: 20,
                                color: context.tone(0xffa6f5e2, 0xff086c59)),
                            onPressed: () => DesktopSettingPage.switch2page(
                                SettingsTabKey.account)))),
            ],
            const SizedBox(height: 20),
          ]));
    });
  }

  Widget _desktop(BuildContext context) {
    final compact = context.narrow;
    return Obx(() {
      final radius =
          BorderRadius.circular(stateGlobal.isMaximized.value ? 0 : 14);
      return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: context.tone(0xff34414c, 0xffd5e0e7))),
          child: ClipRRect(
              borderRadius: radius,
              child: Builder(builder: (context) {
                return Scaffold(
                    body: Column(children: [
                  Container(
                      height: context.centerTitleHeight,
                      color: context.tone(0xff141b22, 0xffffffff),
                      padding:
                          EdgeInsets.only(left: compact ? 16 : 22, right: 9),
                      child: Row(children: [
                        Expanded(
                            child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onPanStart: (_) =>
                                    windowManager.startDragging(),
                                onDoubleTap: () async {
                                  if (await windowManager.isMaximized()) {
                                    await windowManager.unmaximize();
                                  } else {
                                    await windowManager.maximize();
                                  }
                                },
                                child: Row(children: [
                                  Container(
                                      width: 31,
                                      height: 31,
                                      decoration: BoxDecoration(
                                          color: context.tone(
                                              0xff61e4c0, 0xff137e6c),
                                          borderRadius:
                                              BorderRadius.circular(9)),
                                      child: Center(
                                          child: CenterGlyph.logo.icon(
                                              size: 23,
                                              stroke: 2.1,
                                              color: context.tone(
                                                  0xff0d2b26, 0xffffffff)))),
                                  const SizedBox(width: 11),
                                  Flexible(
                                      child: Text(appName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 19,
                                              letterSpacing: -.4,
                                              fontWeight: FontWeight.w600))),
                                ]))),
                        if (!bind.isDisableInstallation() &&
                            !bind.mainIsInstalled())
                          TextButton.icon(
                              style: TextButton.styleFrom(
                                  backgroundColor:
                                      context.tone(0xff1b3333, 0xffdcf4ee),
                                  foregroundColor: context.selectedInk,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 13),
                                  textStyle: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(fontSize: 13)),
                              icon: CenterGlyph.install
                                  .icon(size: 16, color: context.selectedInk),
                              label: Text(
                                  centerLabel('安装到本机', translate('Install'))),
                              onPressed: () async {
                                await rustDeskWinManager.closeAllSubWindows();
                                bind.mainGotoInstall();
                              }),
                        if (!bind.isOutgoingOnly())
                          const OnlineStatusWidget(compact: true),
                        SizedBox(width: compact ? 8 : 21),
                        const SizedBox(height: 18, child: VerticalDivider()),
                        const SizedBox(width: 8),
                        WindowActionPanel(
                            isMainWindow: true,
                            state: tabController.state,
                            tabController: tabController,
                            invisibleTabKeys: _hiddenTabs),
                      ])),
                  const Divider(),
                  Expanded(
                      child: Row(children: [
                    ColoredBox(
                        color: context.tone(0xff131a21, 0xffffffff),
                        child: _navigation(context)),
                    const VerticalDivider(),
                    Expanded(child: Obx(() {
                      final state = tabController.state.value;
                      return PageView(
                          controller: state.pageController,
                          physics: const NeverScrollableScrollPhysics(),
                          children: state.tabs.map((e) => e.page).toList());
                    })),
                  ])),
                ]));
              })));
    });
  }

  @override
  Widget build(BuildContext context) {
    final tabWidget = isWindows &&
            !bind.isIncomingOnly() &&
            !kUseCompatibleUiMode
        ? CenterTheme(
            child:
                DesktopTab(controller: tabController, layoutBuilder: _desktop))
        : Container(
            child: Scaffold(
                backgroundColor: Theme.of(context).colorScheme.background,
                body: DesktopTab(
                  controller: tabController,
                  tail: Offstage(
                    offstage: bind.isIncomingOnly() || bind.isDisableSettings(),
                    child: ActionIcon(
                      message: 'Settings',
                      icon: IconFont.menu,
                      onTap: DesktopTabPage.onAddSetting,
                      isClose: false,
                    ),
                  ),
                )));
    return isMacOS || kUseCompatibleUiMode
        ? tabWidget
        : Obx(
            () => DragToResizeArea(
              resizeEdgeSize: stateGlobal.resizeEdgeSize.value,
              enableResizeEdges: windowManagerEnableResizeEdges,
              child: tabWidget,
            ),
          );
  }
}
