import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../widgets/center_network_dialog.dart';
import '../widgets/center_settings.dart';
import '../widgets/device_center.dart';
import '../widgets/center_label.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/audio_input.dart';
import 'package:flutter_hbb/common/widgets/setting_widgets.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/desktop_home_page.dart';
import 'package:flutter_hbb/common/widgets/keyboard_shortcuts/page_body.dart';
import 'package:flutter_hbb/desktop/pages/desktop_keyboard_shortcuts_page.dart';
import 'package:flutter_hbb/desktop/pages/desktop_tab_page.dart';
import 'package:flutter_hbb/desktop/widgets/remote_toolbar.dart';
import 'package:flutter_hbb/mcp/mcp_manager.dart';
import 'package:flutter_hbb/mobile/widgets/dialog.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/printer_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:flutter_hbb/models/shortcut_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../../common/widgets/dialog.dart';
import '../../common/widgets/login.dart';
import 'package:flutter_hbb/utils/multi_window_manager.dart';

const double _kTabWidth = 200;
const double _kTabHeight = 42;
const double _kCardFixedWidth = 540;
const double _kCardLeftMargin = 15;
const double _kContentHMargin = 15;
const double _kContentHSubMargin = _kContentHMargin + 33;
const double _kCheckBoxLeftMargin = 10;
const double _kRadioLeftMargin = 10;
const double _kListViewBottomMargin = 15;
const double _kTitleFontSize = 20;
const double _kContentFontSize = 15;
const Color _accentColor = MyTheme.accent;
const String _kSettingPageControllerTag = 'settingPageController';
const String _kSettingPageTabKeyTag = 'settingPageTabKey';

class _TabInfo {
  late final SettingsTabKey key;
  late final String label;
  late final IconData unselected;
  late final IconData selected;
  _TabInfo(this.key, this.label, this.unselected, this.selected);
}

enum SettingsTabKey {
  general,
  safety,
  network,
  display,
  account,
  printer,
  input,
  audio,
  files,
  about,
}

class DesktopSettingPage extends StatefulWidget {
  final SettingsTabKey initialTabkey;
  static final _center =
      isWindows && !bind.isIncomingOnly() && !kUseCompatibleUiMode;
  static final List<SettingsTabKey> tabKeys = [
    if (bind.mainGetBuildinOption(key: kOptionHideGeneralSetting) != 'Y')
      SettingsTabKey.general,
    if (!isWeb &&
        !bind.isOutgoingOnly() &&
        !bind.isDisableSettings() &&
        bind.mainGetBuildinOption(key: kOptionHideSecuritySetting) != 'Y')
      SettingsTabKey.safety,
    if (_center) ...[
      SettingsTabKey.display,
      SettingsTabKey.input,
      SettingsTabKey.audio,
      SettingsTabKey.files,
    ],
    if (!bind.isDisableSettings() &&
        bind.mainGetBuildinOption(key: kOptionHideNetworkSetting) != 'Y')
      SettingsTabKey.network,
    if (!_center && !bind.isIncomingOnly()) SettingsTabKey.display,
    if (!_center && !bind.isDisableAccount()) SettingsTabKey.account,
    if (isWindows &&
        !bind.isDisableSettings() &&
        bind.mainGetBuildinOption(key: kOptionHideRemotePrinterSetting) != 'Y')
      SettingsTabKey.printer,
    if (_center && !bind.isDisableAccount()) SettingsTabKey.account,
    SettingsTabKey.about,
  ];

  DesktopSettingPage({Key? key, required this.initialTabkey}) : super(key: key);

  @override
  State<DesktopSettingPage> createState() =>
      _DesktopSettingPageState(initialTabkey);

  static void switch2page(SettingsTabKey page) {
    try {
      int index = tabKeys.indexOf(page);
      if (index == -1) {
        return;
      }
      if (Get.isRegistered<PageController>(tag: _kSettingPageControllerTag) &&
          Get.isRegistered<Rx<SettingsTabKey>>(tag: _kSettingPageTabKeyTag)) {
        DesktopTabPage.onAddSetting(initialPage: page);
        PageController controller =
            Get.find<PageController>(tag: _kSettingPageControllerTag);
        Rx<SettingsTabKey> selected =
            Get.find<Rx<SettingsTabKey>>(tag: _kSettingPageTabKeyTag);
        selected.value = page;
        controller.jumpToPage(index);
      } else {
        DesktopTabPage.onAddSetting(initialPage: page);
      }
    } catch (e) {
      debugPrintStack(label: '$e');
    }
  }
}

class _DesktopSettingPageState extends State<DesktopSettingPage>
    with
        TickerProviderStateMixin,
        AutomaticKeepAliveClientMixin,
        WidgetsBindingObserver {
  late PageController controller;
  late Rx<SettingsTabKey> selectedTab;

  @override
  bool get wantKeepAlive => true;

  final RxBool _block = false.obs;
  final RxBool _canBeBlocked = false.obs;
  Timer? _videoConnTimer;

  _DesktopSettingPageState(SettingsTabKey initialTabkey) {
    var initialIndex = DesktopSettingPage.tabKeys.indexOf(initialTabkey);
    if (initialIndex == -1) {
      initialIndex = 0;
    }
    selectedTab = DesktopSettingPage.tabKeys[initialIndex].obs;
    Get.put<Rx<SettingsTabKey>>(selectedTab, tag: _kSettingPageTabKeyTag);
    controller = PageController(initialPage: initialIndex);
    Get.put<PageController>(controller, tag: _kSettingPageControllerTag);
    controller.addListener(() {
      if (controller.page != null) {
        int page = controller.page!.toInt();
        if (page < DesktopSettingPage.tabKeys.length) {
          selectedTab.value = DesktopSettingPage.tabKeys[page];
        }
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      shouldBeBlocked(_block, canBeBlocked);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _videoConnTimer =
        periodic_immediate(Duration(milliseconds: 1000), () async {
      if (!mounted) {
        return;
      }
      final blocked = await canBeBlocked();
      if (!mounted) {
        return;
      }
      _canBeBlocked.value = blocked;
    });
  }

  @override
  void dispose() {
    _videoConnTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    Get.delete<PageController>(tag: _kSettingPageControllerTag);
    Get.delete<Rx<SettingsTabKey>>(tag: _kSettingPageTabKeyTag);
    // Get.delete does not dispose a plain ChangeNotifier.
    controller.dispose();
    super.dispose();
  }

  List<_TabInfo> _settingTabs() {
    final List<_TabInfo> settingTabs = <_TabInfo>[];
    for (final tab in DesktopSettingPage.tabKeys) {
      switch (tab) {
        case SettingsTabKey.general:
          settingTabs.add(_TabInfo(
              tab, 'General', Icons.settings_outlined, Icons.settings));
          break;
        case SettingsTabKey.safety:
          settingTabs.add(_TabInfo(tab, 'Security',
              Icons.enhanced_encryption_outlined, Icons.enhanced_encryption));
          break;
        case SettingsTabKey.input:
          settingTabs.add(_TabInfo(
              tab,
              centerLabel('键盘与鼠标', 'Keyboard & mouse'),
              Icons.keyboard_outlined,
              Icons.keyboard));
          break;
        case SettingsTabKey.audio:
          settingTabs.add(_TabInfo(
              tab,
              centerLabel('音频与录制', 'Audio & recording'),
              Icons.mic_none,
              Icons.mic));
          break;
        case SettingsTabKey.files:
          settingTabs.add(_TabInfo(
              tab,
              centerLabel('文件与剪贴板', 'Files & clipboard'),
              Icons.folder_outlined,
              Icons.folder));
          break;
        case SettingsTabKey.network:
          settingTabs
              .add(_TabInfo(tab, 'Network', Icons.link_outlined, Icons.link));
          break;
        case SettingsTabKey.display:
          settingTabs.add(_TabInfo(tab, 'Display',
              Icons.desktop_windows_outlined, Icons.desktop_windows));
          break;
        case SettingsTabKey.account:
          settingTabs.add(
              _TabInfo(tab, 'Account', Icons.person_outline, Icons.person));
          break;
        case SettingsTabKey.printer:
          settingTabs
              .add(_TabInfo(tab, 'Printer', Icons.print_outlined, Icons.print));
          break;
        case SettingsTabKey.about:
          settingTabs
              .add(_TabInfo(tab, 'About', Icons.info_outline, Icons.info));
          break;
      }
    }
    return settingTabs;
  }

  List<Widget> _children() {
    final children = List<Widget>.empty(growable: true);
    for (final tab in DesktopSettingPage.tabKeys) {
      switch (tab) {
        case SettingsTabKey.general:
          children.add(const _General());
          break;
        case SettingsTabKey.safety:
          children.add(const _Safety());
          break;
        case SettingsTabKey.input:
        case SettingsTabKey.audio:
        case SettingsTabKey.files:
          children.add(_Display(section: tab));
          break;
        case SettingsTabKey.network:
          children.add(const _Network());
          break;
        case SettingsTabKey.display:
          children.add(const _Display());
          break;
        case SettingsTabKey.account:
          children.add(const _Account());
          break;
        case SettingsTabKey.printer:
          children.add(const _Printer());
          break;
        case SettingsTabKey.about:
          children.add(const _About());
          break;
      }
    }
    return children;
  }

  Widget _buildBlock({required List<Widget> children}) {
    // check both mouseMoveTime and videoConnCount
    return Obx(() {
      final videoConnBlock =
          _canBeBlocked.value && stateGlobal.videoConnCount > 0;
      return Stack(children: [
        buildRemoteBlock(
          block: _block,
          mask: false,
          use: canBeBlocked,
          child: preventMouseKeyBuilder(
            child: Row(children: children),
            block: videoConnBlock,
          ),
        ),
        if (videoConnBlock)
          Container(
            color: Colors.black.withOpacity(0.5),
          )
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (CenterTheme.active(context)) {
      final slim = context.narrow;
      final installed = bind.mainIsInstalled();
      return Padding(
          padding: context.centerInsets,
          child: Column(children: [
            Row(children: [
              Text(translate('Settings'), style: context.pageTitle),
              const Spacer(),
              Container(
                  decoration: BoxDecoration(
                      color: context.tone(0xff1b2630, 0xfff2f6f8),
                      borderRadius: BorderRadius.circular(7)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(children: [
                    CenterGlyph.desk.icon(
                        size: 16, color: context.tone(0xffa9bcc8, 0xff344b5a)),
                    const SizedBox(width: 7),
                    Text(
                        installed
                            ? centerLabel(
                                'Windows · 已安装', 'Windows · Installed')
                            : centerLabel(
                                'Windows · 免安装', 'Windows · Portable'),
                        style: TextStyle(
                            color: context.tone(0xffa9bcc8, 0xff344b5a),
                            fontSize: 12))
                  ])),
            ]),
            SizedBox(height: context.compact ? 16 : 21),
            Expanded(
                child: _buildBlock(children: [
              SizedBox(
                  width: slim ? 136 : 157,
                  child: _listView(tabs: _settingTabs())),
              SizedBox(width: slim ? 12 : 18),
              const VerticalDivider(width: 1),
              SizedBox(width: slim ? 16 : 24),
              Expanded(
                  child: PageView(
                      controller: controller,
                      physics: const NeverScrollableScrollPhysics(),
                      children: _children())),
            ])),
          ]));
    }
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      body: _buildBlock(
        children: <Widget>[
          SizedBox(
            width: _kTabWidth,
            child: Column(
              children: [
                _header(context),
                Flexible(child: _listView(tabs: _settingTabs())),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: Container(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: PageView(
                controller: controller,
                physics: NeverScrollableScrollPhysics(),
                children: _children(),
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    final settingsText = Text(
      translate('Settings'),
      textAlign: TextAlign.left,
      style: const TextStyle(
        color: _accentColor,
        fontSize: _kTitleFontSize,
        fontWeight: FontWeight.w400,
      ),
    );
    return Row(
      children: [
        if (isWeb)
          IconButton(
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              }
            },
            icon: Icon(Icons.arrow_back),
          ).marginOnly(left: 5),
        if (isWeb)
          SizedBox(
            height: 62,
            child: Align(
              alignment: Alignment.center,
              child: settingsText,
            ),
          ).marginOnly(left: 20),
        if (!isWeb)
          SizedBox(
            height: 62,
            child: settingsText,
          ).marginOnly(left: 20, top: 10),
        const Spacer(),
      ],
    );
  }

  Widget _listView({required List<_TabInfo> tabs}) {
    final scrollController = ScrollController();
    return ListView(
      controller: scrollController,
      children: tabs.map((tab) => _listItem(tab: tab)).toList(),
    );
  }

  Widget _listItem({required _TabInfo tab}) {
    return Obx(() {
      bool selected = tab.key == selectedTab.value;
      if (CenterTheme.active(context)) {
        final color = selected
            ? context.selectedInk
            : context.tone(0xffb2c1ce, 0xff576f81);
        final glyph = switch (tab.key) {
          SettingsTabKey.general => CenterGlyph.sliders,
          SettingsTabKey.safety => CenterGlyph.shield,
          SettingsTabKey.display => CenterGlyph.desk,
          SettingsTabKey.input => CenterGlyph.keyboard,
          SettingsTabKey.audio => CenterGlyph.volume,
          SettingsTabKey.files => CenterGlyph.folder,
          SettingsTabKey.network => CenterGlyph.globe,
          SettingsTabKey.printer => CenterGlyph.printer,
          SettingsTabKey.account => CenterGlyph.user,
          SettingsTabKey.about => CenterGlyph.info,
        };
        final label = switch (tab.key) {
          SettingsTabKey.display => centerLabel('远程画面', translate(tab.label)),
          SettingsTabKey.printer => centerLabel('远程打印', translate(tab.label)),
          SettingsTabKey.account => centerLabel('账号', translate(tab.label)),
          SettingsTabKey.input ||
          SettingsTabKey.audio ||
          SettingsTabKey.files =>
            tab.label,
          _ => translate(tab.label),
        };
        return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Material(
                color: selected ? context.selectedFill : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
                child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () => controller.jumpToPage(
                        DesktopSettingPage.tabKeys.indexOf(tab.key)),
                    child: SizedBox(
                        height: context.compact ? 36 : 42,
                        child: Row(children: [
                          const SizedBox(width: 11),
                          glyph.icon(size: 18, color: color),
                          SizedBox(width: context.narrow ? 9 : 12),
                          Expanded(
                              child: Text(label,
                                  maxLines: 2,
                                  style: TextStyle(
                                      fontSize: context.narrow ? 13 : 14,
                                      color: color))),
                        ])))));
      }
      return SizedBox(
        width: _kTabWidth,
        height: _kTabHeight,
        child: InkWell(
          onTap: () {
            if (selectedTab.value != tab.key) {
              int index = DesktopSettingPage.tabKeys.indexOf(tab.key);
              if (index == -1) {
                return;
              }
              controller.jumpToPage(index);
            }
            selectedTab.value = tab.key;
          },
          child: Row(children: [
            Container(
              width: 4,
              height: _kTabHeight * 0.7,
              color: selected ? _accentColor : null,
            ),
            Icon(
              selected ? tab.selected : tab.unselected,
              color: selected ? _accentColor : null,
              size: 20,
            ).marginOnly(left: 13, right: 10),
            Text(
              translate(tab.label),
              style: TextStyle(
                  color: selected ? _accentColor : null,
                  fontWeight: FontWeight.w400,
                  fontSize: _kContentFontSize),
            ),
          ]),
        ),
      );
    });
  }
}

//#region pages

class _General extends StatefulWidget {
  final SettingsTabKey section;
  final List<Widget> sessionOptions;
  const _General(
      {Key? key,
      this.section = SettingsTabKey.general,
      this.sessionOptions = const []})
      : super(key: key);

  @override
  State<_General> createState() => _GeneralState();
}

class _GeneralState extends State<_General> {
  final RxBool serviceStop =
      isWeb ? RxBool(false) : Get.find<RxBool>(tag: 'stop-service');
  RxBool serviceBtnEnabled = true.obs;
  final GlobalKey _minToolbarOptionKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    if (CenterTheme.active(context)) {
      if (widget.section == SettingsTabKey.input) {
        return keyboardShortcuts();
      }
      if (widget.section == SettingsTabKey.audio) {
        return Column(children: [
          CenterGroup(centerLabel('音频', translate('Audio')), [
            if (!bind.isOutgoingOnly()) audio(context),
            ...widget.sessionOptions
          ]),
          record(context)
        ]);
      }
      if (widget.section == SettingsTabKey.network) {
        return CenterGroup(centerLabel('连接方式', 'Connection methods'), [
          ..._connectionMethods(context),
          if (bind.mainGetBuildinOption(key: kOptionHideWebSocketSetting) !=
              'Y')
            Tooltip(
                message:
                    '${translate('websocket_tip')}\n\n${translate('server-oss-not-support-tip')}',
                child: _OptionCheckBox(
                    context, 'Use WebSocket', kOptionAllowWebSocket)),
        ]);
      }
      if (widget.section == SettingsTabKey.files) {
        return _clipboardSync();
      }
      if (widget.section == SettingsTabKey.display) {
        return CenterGroup(centerLabel('本机画面采集', 'Local screen capture'), [
          _OptionCheckBox(
              context, 'Capture screen using DirectX', kOptionDirectxCapture),
          wallpaper()
        ]);
      }
      return ListView(padding: const EdgeInsets.only(bottom: 22), children: [
        theme(),
        _connectionOptions(),
        service(),
        if (!bind.isCustomClient())
          CenterGroup(centerLabel('软件更新', 'Software updates'), [
            _OptionCheckBox(context, 'Check for software update on startup',
                kOptionEnableCheckUpdate,
                isServer: false),
            if (bind.mainIsInstalled())
              _OptionCheckBox(context, 'Auto update', kOptionAllowAutoUpdate),
          ]),
        mcpServer(),
        other(),
      ]);
    }
    final scrollController = ScrollController();
    final showMcpServer = !isWeb && !bind.isIncomingOnly();
    return ListView(
      controller: scrollController,
      // The MCP card, once on, makes lazy scroll-extent estimates jump at the
      // bottom.
      cacheExtent:
          showMcpServer && mainGetLocalBoolOptionSync(kOptionEnableMcpServer)
              ? double.infinity
              : null,
      children: [
        if (!isWeb) service(),
        theme(),
        _Card(title: 'Language', children: [language()]),
        if (!isWeb) hwcodec(),
        if (!isWeb) audio(context),
        if (!isWeb) record(context),
        if (!isWeb) WaylandCard(),
        other(),
        if (showMcpServer) mcpServer(),
        if (!bind.isIncomingOnly()) keyboardShortcuts(),
      ],
    ).marginOnly(
        bottom: CenterTheme.active(context) ? 0 : _kListViewBottomMargin);
  }

  Widget keyboardShortcuts() {
    // The bindings JSON (LocalConfig key `keyboard-shortcuts`) holds three
    // flags + the bindings list: {enabled, pass_through, bindings}. When the
    // master is off, the pass-through toggle and the Configure entry are
    // hidden — both are meaningless without an active matcher.
    return StatefulBuilder(builder: (context, setLocalState) {
      final enabled = ShortcutModel.isEnabled();
      final center = CenterTheme.active(context);
      final options = <Widget>[
        if (center) _unicodeInput(),
        _OptionCheckBox(
          context,
          'Enable keyboard shortcuts in remote session',
          kShortcutLocalConfigKey,
          isServer: false,
          optGetter: ShortcutModel.isEnabled,
          optSetter: (_, v) async {
            await ShortcutModel.setEnabled(v);
            setLocalState(() {});
          },
        ),
        if (enabled) ...[
          _OptionCheckBox(
            context,
            'Pass-through to remote',
            kShortcutLocalConfigKey,
            isServer: false,
            optGetter: ShortcutModel.isPassThrough,
            optSetter: (_, v) async {
              await ShortcutModel.setPassThrough(v);
              setLocalState(() {});
            },
            trailing: const InfoTooltipIcon(tipKey: 'shortcut-passthrough-tip'),
          ),
          _ShortcutsConfigureRow(),
        ],
      ];
      if (center)
        return Column(children: [
          for (final (index, option) in options.indexed) ...[
            if (index > 0) const Divider(height: 1),
            option
          ]
        ]);
      return _Card(title: 'Keyboard shortcuts', children: options);
    });
  }

  Widget theme() {
    final current = MyTheme.getThemeModePreference().toShortString();
    onChanged(String value) async {
      await MyTheme.changeDarkMode(MyTheme.themeModeFromString(value));
      setState(() {});
    }

    final isOptFixed = isOptionFixed(kCommConfKeyTheme);
    if (CenterTheme.active(context)) {
      return CenterGroup(centerLabel('外观', 'Appearance'), [
        CenterRow(
            translate('Theme'),
            CenterChoices({
              'light': centerLabel('浅色', translate('Light')),
              'dark': centerLabel('深色', translate('Dark')),
              'system': centerLabel('跟随系统', translate('Follow System')),
            }, current, isOptFixed ? null : onChanged)),
        CenterRow(centerLabel('显示语言', translate('Language')), language()),
      ]);
    }
    return _Card(title: 'Theme', children: [
      _Radio<String>(context,
          value: 'light',
          groupValue: current,
          label: 'Light',
          onChanged: isOptFixed ? null : onChanged),
      _Radio<String>(context,
          value: 'dark',
          groupValue: current,
          label: 'Dark',
          onChanged: isOptFixed ? null : onChanged),
      _Radio<String>(context,
          value: 'system',
          groupValue: current,
          label: 'Follow System',
          onChanged: isOptFixed ? null : onChanged),
    ]);
  }

  Widget service() {
    if (bind.isOutgoingOnly()) {
      return const Offstage();
    }

    final hideStopService =
        bind.mainGetBuildinOption(key: kOptionHideStopService) == 'Y';

    return Obx(() {
      if (hideStopService && !serviceStop.value) {
        return const Offstage();
      }

      void changeService() async {
        serviceBtnEnabled.value = false;
        await start_service(serviceStop.value);
        // enable the button after 1 second
        Future.delayed(const Duration(seconds: 1), () {
          serviceBtnEnabled.value = true;
        });
      }

      if (CenterTheme.active(context)) {
        final stopped = serviceStop.value;
        return CenterGroup(centerLabel('本机服务', translate('Service')), [
          CenterRow(
              centerLabel('远程连接服务', 'Remote access service'),
              OutlinedButton(
                  onPressed: serviceBtnEnabled.value ? changeService : null,
                  child: Text(stopped
                      ? centerLabel('启动服务', translate('Start service'))
                      : centerLabel('停止服务', translate('Stop service')))),
              note: stopped
                  ? centerLabel(
                      '已停止，无法接收远程连接', translate('Service is not running'))
                  : centerLabel(
                      '运行中，可接收远程连接', 'Running, ready for connections')),
        ]);
      }
      return _Card(title: 'Service', children: [
        _Button(serviceStop.value ? 'Start' : 'Stop', changeService,
            enabled: serviceBtnEnabled.value)
      ]);
    });
  }

  Widget _connectionOptions() =>
      CenterGroup(centerLabel('连接与窗口', 'Connections & windows'), [
        _OptionCheckBox(
            context, 'Open connection in new tab', kOptionOpenNewConnInTabs,
            isServer: false),
        _OptionCheckBox(context, 'Confirm before closing multiple tabs',
            kOptionEnableConfirmClosingTabs,
            isServer: false),
        _OptionCheckBox(context, 'allow-remote-toolbar-docking-any-edge',
            kOptionAllowMultiEdgeToolbarDock,
            isServer: false,
            optGetter: toolbarDockingEnabled,
            optSetter: (key, enabled) => bind.mainSetLocalOption(
                key: key, value: enabled ? 'Y' : 'N'),
            update: (_) => reloadAllWindows()),
        _OptionCheckBox(context, 'keep-awake-during-outgoing-sessions-label',
            kOptionKeepAwakeDuringOutgoingSessions,
            isServer: false),
      ]);

  Widget _unicodeInput() =>
      _OptionCheckBox(context, 'Enable Unicode input', kOptionAllowUnicodeInput,
          isServer: false,
          trailing: const InfoTooltipIcon(tipKey: 'unicode-input-tip'));

  Widget _clipboardSync() => Tooltip(
      message: translate('sync-clipboard-between-sessions-tip'),
      child: _OptionCheckBox(context, 'Sync clipboard between sessions',
          kOptionAllowSyncClipboardBetweenSessions,
          isServer: false));
  Widget other() {
    final incomingOnly = bind.isIncomingOnly();
    final outgoingOnly = bind.isOutgoingOnly();
    final showAutoUpdate = (isWindows && bind.mainIsInstalled()) ||
        (isMacOS &&
            bind.mainIsInstalled() &&
            bind.mainIsInstalledDaemon(prompt: false) &&
            !bind.isCustomClient());
    final children = <Widget>[
      if (!isWeb && isWindows && !incomingOnly && !CenterTheme.active(context))
        _unicodeInput(),
      if (!isWeb && !incomingOnly && !CenterTheme.active(context))
        _OptionCheckBox(context, 'Confirm before closing multiple tabs',
            kOptionEnableConfirmClosingTabs,
            isServer: false),
      if (!incomingOnly && !CenterTheme.active(context))
        _OptionCheckBox(
          context,
          'allow-remote-toolbar-docking-any-edge',
          kOptionAllowMultiEdgeToolbarDock,
          isServer: false,
          update: (_) {
            reloadAllWindows();
          },
        ),
      if (!isWeb && !outgoingOnly && !CenterTheme.active(context))
        _OptionCheckBox(context, 'Adaptive bitrate', kOptionEnableAbr),
      if (!isWeb && !CenterTheme.active(context)) wallpaper(),
      if (!isWeb && !incomingOnly) ...[
        if (!CenterTheme.active(context))
          _OptionCheckBox(
            context,
            'Open connection in new tab',
            kOptionOpenNewConnInTabs,
            isServer: false,
          ),
        Tooltip(
          message: translate('port-forward-mux-tip'),
          child: _OptionCheckBox(
            context,
            'Reuse one connection for port forwarding',
            kOptionEnablePortForwardMux,
            isServer: false,
          ),
        ),
        // though this is related to GUI, but opengl problem affects all users, so put in config rather than local
        if (isLinux)
          Tooltip(
            message: translate('software_render_tip'),
            child: _OptionCheckBox(
              context,
              "Always use software rendering",
              kOptionAllowAlwaysSoftwareRender,
            ),
          ),
        if (!isWeb)
          Tooltip(
            message: translate('texture_render_tip'),
            child: _OptionCheckBox(
              context,
              "Use texture rendering",
              kOptionTextureRender,
              optGetter: bind.mainGetUseTextureRender,
              optSetter: (k, v) async =>
                  await bind.mainSetLocalOption(key: k, value: v ? 'Y' : 'N'),
            ),
          ),
        if (isWindows)
          Tooltip(
            message: translate('d3d_render_tip'),
            child: _OptionCheckBox(
              context,
              "Use D3D rendering",
              kOptionD3DRender,
              isServer: false,
            ),
          ),
      ],
      if (!isWeb && !bind.isCustomClient() && !CenterTheme.active(context))
        _OptionCheckBox(
          context,
          'Check for software update on startup',
          kOptionEnableCheckUpdate,
          isServer: false,
        ),
      if (showAutoUpdate &&
          (!CenterTheme.active(context) || bind.isCustomClient()))
        _OptionCheckBox(
          context,
          'Auto update',
          kOptionAllowAutoUpdate,
          isServer: true,
        ),
      if (isWindows && !outgoingOnly && !CenterTheme.active(context))
        _OptionCheckBox(
          context,
          'Capture screen using DirectX',
          kOptionDirectxCapture,
        ),
      if (!isWeb &&
          !incomingOnly &&
          (!CenterTheme.active(context) ||
              !DesktopSettingPage.tabKeys.contains(SettingsTabKey.network)))
        ..._connectionMethods(context),
      if (isWeb && !incomingOnly) ...webrtcOptions(context),
      if (!isWeb && !incomingOnly && !CenterTheme.active(context))
        _clipboardSync(),
    ];

    // Add client-side wakelock option for desktop platforms
    if (!bind.isIncomingOnly() && !CenterTheme.active(context)) {
      children.add(_OptionCheckBox(
        context,
        'keep-awake-during-outgoing-sessions-label',
        kOptionKeepAwakeDuringOutgoingSessions,
        isServer: false,
      ));
    }

    if (!bind.isDisableAccount()) {
      children.add(_OptionCheckBox(
        context,
        'note-at-conn-end-tip',
        kOptionAllowAskForNoteAtEndOfConnection,
        isServer: false,
        optSetter: (key, value) async {
          if (value && !gFFI.userModel.isLogin) {
            final res = await loginDialog();
            if (res != true) return;
          }
          await mainSetLocalBoolOption(key, value);
        },
      ));
    }
    children.add(_OptionCheckBox(
      context,
      'Show monitor switch button on the main toolbar',
      kOptionAllowMonitorSwitchMainToolbar,
      isServer: false,
      update: (enabled) async {
        if (!enabled) {
          await mainSetLocalBoolOption(
              kOptionAllowMonitorSwitchMinToolbar, false);
        }
        if (mounted) setState(() {});
        reloadAllWindows();
        if (enabled) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final ctx = _minToolbarOptionKey.currentContext;
            if (ctx != null) {
              Scrollable.ensureVisible(
                ctx,
                alignment: 0.5,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
              );
            }
          });
        }
      },
    ));
    if (mainGetLocalBoolOptionSync(kOptionAllowMonitorSwitchMainToolbar)) {
      children.add(KeyedSubtree(
        key: _minToolbarOptionKey,
        child: _OptionCheckBox(
          context,
          'Show on the minimized toolbar',
          kOptionAllowMonitorSwitchMinToolbar,
          isServer: false,
          update: (_) {
            reloadAllWindows();
          },
        ).marginOnly(left: _kCheckBoxLeftMargin * 3),
      ));
    }
    return _Card(title: 'Other', children: children);
  }

  Widget mcpServer() {
    return _Card(
        title: CenterTheme.active(context)
            ? centerLabel('工具', 'Tools')
            : 'MCP server',
        children: [
          Tooltip(
            message: translate('mcp-server-tip'),
            child: _OptionCheckBox(
              context,
              'Enable MCP server',
              kOptionEnableMcpServer,
              isServer: false,
              update: (_) async {
                await McpServerManager.instance.sync();
                if (mounted) setState(() {});
              },
            ),
          ),
          if (mainGetLocalBoolOptionSync(kOptionEnableMcpServer))
            const _McpConnectionInfo(),
        ]);
  }

  Widget wallpaper() {
    if (bind.isOutgoingOnly()) {
      return const Offstage();
    }

    return futureBuilder(future: () async {
      final support = await bind.mainSupportRemoveWallpaper();
      return support;
    }(), hasData: (data) {
      if (data is bool && data == true) {
        bool value = mainGetBoolOptionSync(kOptionAllowRemoveWallpaper);
        return Row(
          children: [
            Flexible(
              child: _OptionCheckBox(
                context,
                'Remove wallpaper during incoming sessions',
                kOptionAllowRemoveWallpaper,
                update: (bool v) {
                  setState(() {});
                },
              ),
            ),
            if (value)
              _CountDownButton(
                text: 'Test',
                second: 5,
                onPressed: () {
                  bind.mainTestWallpaper(second: 5);
                },
              )
          ],
        );
      }

      return Offstage();
    });
  }

  Widget hwcodec() {
    final hwcodec = bind.mainHasHwcodec();
    final vram = bind.mainHasVram();
    return Offstage(
      offstage: !(hwcodec || vram),
      child: _Card(title: 'Hardware Codec', children: [
        _OptionCheckBox(
          context,
          'Enable hardware codec',
          kOptionEnableHwcodec,
          update: (bool v) {
            if (v) {
              bind.mainCheckHwcodec();
            }
          },
        )
      ]),
    );
  }

  Widget audio(BuildContext context) {
    if (bind.isOutgoingOnly()) {
      return const Offstage();
    }

    Widget builder(List<String> devices, String currentDevice,
        AudioINputSetDevice setDevice) {
      if (CenterTheme.active(context)) {
        return CenterRow(
            centerLabel('音频输入设备', translate('Audio Input Device')),
            CenterSelect(
                {for (final name in devices) name: name}, currentDevice, (key) {
              setDevice(key);
              setState(() {});
            }));
      }
      final child = ComboBox(
        keys: devices,
        values: devices,
        initialKey: currentDevice,
        onChanged: (key) async {
          setDevice(key);
          setState(() {});
        },
      ).marginOnly(left: _kContentHMargin);
      return _Card(title: 'Audio Input Device', children: [child]);
    }

    return AudioInput(builder: builder, isCm: false, isVoiceCall: false);
  }

  Widget record(BuildContext context) {
    final showRootDir = isWindows && bind.mainIsInstalled();
    return futureBuilder(future: () async {
      String user_dir = bind.mainVideoSaveDirectory(root: false);
      String root_dir =
          showRootDir ? bind.mainVideoSaveDirectory(root: true) : '';
      bool user_dir_exists = await Directory(user_dir).exists();
      bool root_dir_exists =
          showRootDir ? await Directory(root_dir).exists() : false;
      return {
        'user_dir': user_dir,
        'root_dir': root_dir,
        'user_dir_exists': user_dir_exists,
        'root_dir_exists': root_dir_exists,
      };
    }(), hasData: (data) {
      Map<String, dynamic> map = data as Map<String, dynamic>;
      String user_dir = map['user_dir']!;
      String root_dir = map['root_dir']!;
      bool root_dir_exists = map['root_dir_exists']!;
      bool user_dir_exists = map['user_dir_exists']!;
      Future<void> changeDirectory() async {
        String? initialDirectory;
        if (await Directory.fromUri(Uri.directory(user_dir)).exists()) {
          initialDirectory = user_dir;
        }
        String? selectedDirectory = await FilePicker.platform
            .getDirectoryPath(initialDirectory: initialDirectory);
        if (selectedDirectory != null) {
          await bind.mainSetLocalOption(
              key: kOptionVideoSaveDirectory, value: selectedDirectory);
          if (mounted) setState(() {});
        }
      }

      final center = CenterTheme.active(context);
      return _Card(
          title: center
              ? centerLabel('会话录制', translate('Recording'))
              : 'Recording',
          children: [
            if (!bind.isOutgoingOnly())
              _OptionCheckBox(context, 'Automatically record incoming sessions',
                  kOptionAllowAutoRecordIncoming),
            if (!bind.isIncomingOnly())
              _OptionCheckBox(context, 'Automatically record outgoing sessions',
                  kOptionAllowAutoRecordOutgoing,
                  isServer: false),
            if (center) ...[
              if (!(showRootDir && bind.isIncomingOnly()))
                CenterRow(
                    centerLabel('录像保存位置', translate('Directory')),
                    OutlinedButton(
                        onPressed: isOptionFixed(kOptionVideoSaveDirectory)
                            ? null
                            : changeDirectory,
                        child: Text(centerLabel('更改目录', translate('Change')))),
                    note: user_dir,
                    onNoteTap: user_dir_exists
                        ? () => launchUrl(Uri.file(user_dir))
                        : null),
              if (showRootDir && !bind.isOutgoingOnly())
                CenterRow(
                    centerLabel('系统录像保存位置', 'System recording directory'),
                    OutlinedButton(
                        onPressed: root_dir_exists
                            ? () => launchUrl(Uri.file(root_dir))
                            : null,
                        child: Text(translate('Open'))),
                    note: root_dir)
            ] else ...[
              if (showRootDir && !bind.isOutgoingOnly())
                Row(
                  children: [
                    Text(
                        '${translate(bind.isIncomingOnly() ? "Directory" : "Incoming")}:'),
                    Expanded(
                      child: GestureDetector(
                          onTap: root_dir_exists
                              ? () => launchUrl(Uri.file(root_dir))
                              : null,
                          child: Text(
                            root_dir,
                            softWrap: true,
                            style: root_dir_exists
                                ? const TextStyle(
                                    decoration: TextDecoration.underline)
                                : null,
                          )).marginOnly(left: 10),
                    ),
                  ],
                ).marginOnly(left: _kContentHMargin),
              if (!(showRootDir && bind.isIncomingOnly()))
                Row(
                  children: [
                    Text(
                        '${translate((showRootDir && !bind.isOutgoingOnly()) ? "Outgoing" : "Directory")}:'),
                    Expanded(
                      child: GestureDetector(
                          onTap: user_dir_exists
                              ? () => launchUrl(Uri.file(user_dir))
                              : null,
                          child: Text(
                            user_dir,
                            softWrap: true,
                            style: user_dir_exists
                                ? const TextStyle(
                                    decoration: TextDecoration.underline)
                                : null,
                          )).marginOnly(left: 10),
                    ),
                    ElevatedButton(
                            onPressed: isOptionFixed(kOptionVideoSaveDirectory)
                                ? null
                                : changeDirectory,
                            child: Text(translate('Change')))
                        .marginOnly(left: 5),
                  ],
                ).marginOnly(left: _kContentHMargin),
            ]
          ]);
    });
  }

  Widget language() {
    return futureBuilder(future: () async {
      String langs = await bind.mainGetLangs();
      return {'langs': langs};
    }(), hasData: (res) {
      Map<String, String> data = res as Map<String, String>;
      List<dynamic> langsList = jsonDecode(data['langs']!);
      Map<String, String> langsMap = {for (var v in langsList) v[0]: v[1]};
      List<String> keys = langsMap.keys.toList();
      List<String> values = langsMap.values.toList();
      keys.insert(0, defaultOptionLang);
      values.insert(0, translate('Default'));
      String currentKey = bind.mainGetLocalOption(key: kCommConfKeyLang);
      if (!keys.contains(currentKey)) {
        currentKey = defaultOptionLang;
      }
      final isOptFixed = isOptionFixed(kCommConfKeyLang);
      Future<void> changeLanguage(String key) async {
        await bind.mainSetLocalOption(key: kCommConfKeyLang, value: key);
        if (isWeb) reloadCurrentWindow();
        if (!isWeb) reloadAllWindows();
        if (!isWeb) bind.mainChangeLanguage(lang: key);
      }

      if (CenterTheme.active(context)) {
        final choices = Map.fromIterables(keys, values);
        if (currentKey == defaultOptionLang) {
          choices[defaultOptionLang] =
              centerLabel('简体中文', translate('Default'));
        }
        return CenterSelect(
            choices, currentKey, isOptFixed ? null : changeLanguage);
      }
      return ComboBox(
        keys: keys,
        values: values,
        initialKey: currentKey,
        onChanged: changeLanguage,
        enabled: !isOptFixed,
      ).marginOnly(left: _kContentHMargin);
    });
  }

  List<Widget> _connectionMethods(BuildContext context) => [
        _OptionCheckBox(
            context, 'Enable TCP hole punching', kOptionEnableTcpPunch,
            isServer: false),
        _OptionCheckBox(
            context, 'Enable UDP hole punching', kOptionEnableUdpPunch,
            isServer: false),
        _OptionCheckBox(
            context, 'Enable IPv6 P2P connection', kOptionEnableIpv6Punch,
            isServer: false),
        ...webrtcOptions(context),
      ];
  // How long an already-connected relay is held back to give the direct WebRTC
  // attempt a chance to win. It only means anything while WebRTC is on, so it
  // follows the checkbox as an indented sub-option and is hidden outright when
  // the box is clear — the shape `directIp` uses for its port.
  List<Widget> webrtcOptions(BuildContext context) {
    final stored = bind.mainGetLocalOption(key: kOptionRelayFallbackDelay);
    final controller = TextEditingController(text: stored);
    // What the field holds against what is saved. Apply is offered only while
    // the two differ, so an untouched field shows no button at all, and neither
    // does one typed back to its saved value or cleared when nothing was saved
    // — the state an "edited" flag alone would still call dirty.
    final typed = RxString(stored);
    final saved = RxString(stored);
    return [
      _OptionCheckBox(
        context,
        'Enable WebRTC P2P connection',
        kOptionEnableWebrtc,
        isServer: false,
        update: (_) => setState(() {}),
      ),
      () {
        final enabled = mainGetLocalBoolOptionSync(kOptionEnableWebrtc);
        final isOptFixed = isOptionFixed(kOptionRelayFallbackDelay);
        return Offstage(
          offstage: !enabled,
          child: Tooltip(
            message: translate('relay-fallback-delay-tip'),
            child: _SubLabeledWidget(
              context,
              'Relay fallback delay in seconds',
              Row(children: [
                SizedBox(
                  width: 95,
                  child: TextField(
                    controller: controller,
                    enabled: enabled && !isOptFixed,
                    onChanged: (v) => typed.value = v,
                    inputFormatters: [
                      // Seconds, at most one decimal. Clearing the field is
                      // allowed and restores the built-in default.
                      FilteringTextInputFormatter.allow(
                          RegExp(r'^([0-9]|[1-9][0-9])(\.[0-9]?)?$')),
                    ],
                    decoration: const InputDecoration(
                      hintText: '2.5',
                      contentPadding:
                          EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                    ),
                  ).workaroundFreezeLinuxMint().marginOnly(right: 15),
                ),
                Obx(() => Offstage(
                      offstage: typed.value.trim() == saved.value.trim(),
                      child: ElevatedButton(
                        onPressed: enabled &&
                                !isOptFixed &&
                                !typed.value.trim().endsWith('.') &&
                                double.tryParse(typed.value.trim()) != 0
                            ? () async {
                                final v = controller.text.trim();
                                await bind.mainSetLocalOption(
                                    key: kOptionRelayFallbackDelay, value: v);
                                if (controller.text != v) controller.text = v;
                                typed.value = v;
                                saved.value = v;
                              }
                            : null,
                        child: Text(translate('Apply')),
                      ),
                    ))
              ]),
              enabled: enabled && !isOptFixed,
            ),
          ),
        );
      }(),
    ];
  }
}

enum _AccessMode {
  custom,
  full,
  view,
}

class _Safety extends StatefulWidget {
  const _Safety({Key? key}) : super(key: key);

  @override
  State<_Safety> createState() => _SafetyState();
}

class _SafetyState extends State<_Safety> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  bool locked = bind.mainIsInstalled();
  final scrollController = ScrollController();

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SingleChildScrollView(
            controller: scrollController,
            child: Column(
              children: [
                _lock(locked, 'Unlock Security Settings', () {
                  locked = false;
                  setState(() => {});
                }),
                preventMouseKeyBuilder(
                  block: locked,
                  child: Opacity(
                      opacity: CenterTheme.active(context) && locked ? 0.62 : 1,
                      child: Column(children: [
                        if (CenterTheme.active(context)) ...[
                          password(context),
                          permissions(context),
                          more(context),
                          if (!isChangeIdDisabled())
                            CenterGroup(centerLabel('设备标识', 'Device ID'),
                                [CenterRow(translate('ID'), changeId())]),
                        ] else ...[
                          permissions(context),
                          password(context),
                          _Card(title: '2FA', children: [tfa()]),
                          if (!isChangeIdDisabled())
                            _Card(title: 'ID', children: [changeId()]),
                          more(context),
                        ]
                      ])),
                ),
              ],
            ))
        .marginOnly(
            bottom: CenterTheme.active(context) ? 0 : _kListViewBottomMargin);
  }

  Widget tfa() {
    bool enabled = !locked;
    // Simple temp wrapper for PR check
    tmpWrapper() {
      RxBool has2fa = bind.mainHasValid2FaSync().obs;
      RxBool hasBot = bind.mainHasValidBotSync().obs;
      update() async {
        has2fa.value = bind.mainHasValid2FaSync();
        setState(() {});
      }

      onChanged(bool? checked) async {
        if (checked == false) {
          CommonConfirmDialog(
              gFFI.dialogManager, translate('cancel-2fa-confirm-tip'), () {
            change2fa(callback: update);
          });
        } else {
          change2fa(callback: update);
        }
      }

      final tfa = CenterTheme.active(context)
          ? Obx(() => CenterRow(
              centerLabel('双重验证', translate('enable-2fa-title')),
              OutlinedButton(
                  onPressed: enabled ? () => onChanged(!has2fa.value) : null,
                  child: Text(has2fa.value
                      ? centerLabel('停用', translate('Disable'))
                      : centerLabel('启用', translate('Enable'))))))
          : GestureDetector(
              child: InkWell(
                child: Obx(() => Row(
                      children: [
                        Checkbox(
                                value: has2fa.value,
                                onChanged: enabled ? onChanged : null)
                            .marginOnly(right: 5),
                        Expanded(
                            child: Text(
                          translate('enable-2fa-title'),
                          style: TextStyle(
                              color: disabledTextColor(context, enabled)),
                        ))
                      ],
                    )),
              ),
              onTap: () {
                onChanged(!has2fa.value);
              },
            ).marginOnly(left: _kCheckBoxLeftMargin);
      if (!has2fa.value) {
        return tfa;
      }
      updateBot() async {
        hasBot.value = bind.mainHasValidBotSync();
        setState(() {});
      }

      onChangedBot(bool? checked) async {
        if (checked == false) {
          CommonConfirmDialog(
              gFFI.dialogManager, translate('cancel-bot-confirm-tip'), () {
            changeBot(callback: updateBot);
          });
        } else {
          changeBot(callback: updateBot);
        }
      }

      final bot = GestureDetector(
        child: Tooltip(
          waitDuration: Duration(milliseconds: 300),
          message: translate("enable-bot-tip"),
          child: InkWell(
              child: Obx(() => Row(
                    children: [
                      Checkbox(
                              value: hasBot.value,
                              onChanged: enabled ? onChangedBot : null)
                          .marginOnly(right: 5),
                      Expanded(
                          child: Text(
                        translate('Telegram bot'),
                        style: TextStyle(
                            color: disabledTextColor(context, enabled)),
                      ))
                    ],
                  ))),
        ),
        onTap: () {
          onChangedBot(!hasBot.value);
        },
      ).marginOnly(left: _kCheckBoxLeftMargin + 30);

      final trust = Row(
        children: [
          Flexible(
            child: Tooltip(
              waitDuration: Duration(milliseconds: 300),
              message: translate("enable-trusted-devices-tip"),
              child: _OptionCheckBox(context, "Enable trusted devices",
                  kOptionEnableTrustedDevices,
                  optSetter: (key, value) async {
                    try {
                      await mainSetBoolOption(key, value);
                    } catch (error) {
                      showToast(error.toString());
                    }
                  },
                  enabled: !locked,
                  update: (v) {
                    setState(() {});
                  }),
            ),
          ),
          if (mainGetBoolOptionSync(kOptionEnableTrustedDevices))
            ElevatedButton(
                onPressed: locked
                    ? null
                    : () {
                        manageTrustedDeviceDialog();
                      },
                child: Text(translate('Manage trusted devices')))
        ],
      ).marginOnly(left: 30);

      return Column(
        children: [
          tfa,
          bot,
          trust,
          if (mainGetBoolOptionSync(kOptionEnableTrustedDevices))
            trustedDeviceExpiration(
              enabled: !locked,
              onChanged: () {
                if (mounted) setState(() {});
              },
            ).marginOnly(
              left: _kCheckBoxLeftMargin + 20 + _kContentHSubMargin,
              top: _kContentHMargin,
            ),
        ],
      );
    }

    return tmpWrapper();
  }

  Widget changeId() {
    return ChangeNotifierProvider.value(
        value: gFFI.serverModel,
        child: Consumer<ServerModel>(builder: ((context, model, child) {
          if (CenterTheme.active(context)) {
            return OutlinedButton(
                onPressed:
                    !locked && model.connectStatus > 0 ? changeIdDialog : null,
                child: Text(translate('Change ID')));
          }
          return _Button('Change ID', changeIdDialog,
              enabled: !locked && model.connectStatus > 0);
        })));
  }

  Widget permissions(BuildContext context) {
    bool enabled = !locked;
    // Simple temp wrapper for PR check
    tmpWrapper() {
      String accessMode = bind.mainGetOptionSync(key: kOptionAccessMode);
      _AccessMode mode;
      if (accessMode == 'full') {
        mode = _AccessMode.full;
      } else if (accessMode == 'view') {
        mode = _AccessMode.view;
      } else {
        mode = _AccessMode.custom;
      }
      String initialKey;
      bool? fakeValue;
      switch (mode) {
        case _AccessMode.custom:
          initialKey = '';
          fakeValue = null;
          break;
        case _AccessMode.full:
          initialKey = 'full';
          fakeValue = true;
          break;
        case _AccessMode.view:
          initialKey = 'view';
          fakeValue = false;
          break;
      }

      Future<void> changeAccess(String mode) async {
        await bind.mainSetOption(key: kOptionAccessMode, value: mode);
        setState(() {});
      }

      final controls = <Widget>[
        _OptionCheckBox(context, 'Enable keyboard/mouse', kOptionEnableKeyboard,
            enabled: enabled, fakeValue: fakeValue),
        _OptionCheckBox(context, 'Enable clipboard', kOptionEnableClipboard,
            enabled: enabled, fakeValue: fakeValue),
        _OptionCheckBox(
            context, 'Enable file transfer', kOptionEnableFileTransfer,
            enabled: enabled, fakeValue: fakeValue),
        _OptionCheckBox(context, 'Enable audio', kOptionEnableAudio,
            enabled: enabled, fakeValue: fakeValue),
        if (isWindows)
          _OptionCheckBox(
              context, 'Enable remote printer', kOptionEnableRemotePrinter,
              enabled: enabled, fakeValue: fakeValue),
        _OptionCheckBox(context, 'Enable camera', kOptionEnableCamera,
            enabled: enabled, fakeValue: fakeValue),
        _OptionCheckBox(context, 'Enable terminal', kOptionEnableTerminal,
            enabled: enabled, fakeValue: fakeValue),
        _OptionCheckBox(context, 'Enable TCP tunneling', kOptionEnableTunnel,
            enabled: enabled, fakeValue: fakeValue),
        _OptionCheckBox(
            context, 'Enable remote restart', kOptionEnableRemoteRestart,
            enabled: enabled, fakeValue: fakeValue),
        _OptionCheckBox(
            context, 'Enable recording session', kOptionEnableRecordSession,
            enabled: enabled, fakeValue: fakeValue),
        if (isWindows)
          _OptionCheckBox(
              context, 'Enable blocking user input', kOptionEnableBlockInput,
              enabled: enabled, fakeValue: fakeValue),
        if (bind.mainSupportedPrivacyModeImpls() != '[]')
          _OptionCheckBox(
              context, 'Enable privacy mode', kOptionEnablePrivacyMode,
              enabled: enabled, fakeValue: fakeValue),
        _OptionCheckBox(context, 'Enable remote configuration modification',
            kOptionAllowRemoteConfigModification,
            enabled: enabled, fakeValue: fakeValue),
      ];
      if (CenterTheme.active(context)) {
        return CenterGroup(centerLabel('访问权限', translate('Permissions')), [
          CenterRow(
              centerLabel('权限模式', 'Access mode'),
              CenterSelect(
                  {
                    defaultOptionAccessMode:
                        centerLabel('自定义', translate('Custom')),
                    'full': centerLabel('完全访问', translate('Full Access')),
                    'view': centerLabel('仅共享屏幕', translate('Screen Share'))
                  },
                  mode == _AccessMode.custom
                      ? defaultOptionAccessMode
                      : initialKey,
                  enabled && !isOptionFixed(kOptionAccessMode)
                      ? changeAccess
                      : null)),
          ...controls
        ], suffix: [
          Text(centerLabel('对方连接本机时', 'Incoming sessions'),
              style: TextStyle(color: context.subtle, fontSize: 12))
        ]);
      }
      return _Card(title: 'Permissions', children: [
        ComboBox(
                keys: [
              defaultOptionAccessMode,
              'full',
              'view',
            ],
                values: [
              translate('Custom'),
              translate('Full Access'),
              translate('Screen Share'),
            ],
                enabled: enabled && !isOptionFixed(kOptionAccessMode),
                initialKey: initialKey,
                onChanged: changeAccess)
            .marginOnly(left: _kContentHMargin),
        Column(children: controls)
      ]);
    }

    return tmpWrapper();
  }

  Widget password(BuildContext context) {
    return ChangeNotifierProvider.value(
        value: gFFI.serverModel,
        child: Consumer<ServerModel>(builder: ((context, model, child) {
          List<String> passwordKeys = [
            kUseTemporaryPassword,
            kUsePermanentPassword,
            kUseBothPasswords,
          ];
          List<String> passwordValues = [
            translate('Use one-time password'),
            translate('Use permanent password'),
            translate('Use both passwords'),
          ];
          bool tmpEnabled = model.verificationMethod != kUsePermanentPassword;
          bool permEnabled = model.verificationMethod != kUseTemporaryPassword;
          String currentValue =
              passwordValues[passwordKeys.indexOf(model.verificationMethod)];
          Future<void> selectPassword(String key) async {
            callback() async {
              await model.setVerificationMethod(key);
              await model.updatePasswordModel();
            }

            if (key == kUsePermanentPassword &&
                (await bind.mainGetCommon(key: "permanent-password-set")) !=
                    "true") {
              if (isChangePermanentPasswordDisabled()) {
                await callback();
                return;
              }
              setPasswordDialog(notEmptyCallback: callback);
            } else {
              await callback();
            }
          }

          List<Widget> radios = passwordValues
              .map((value) => _Radio<String>(
                    context,
                    value: value,
                    groupValue: currentValue,
                    label: value,
                    onChanged: locked
                        ? null
                        : (value) => selectPassword(
                            passwordKeys[passwordValues.indexOf(value)]),
                  ))
              .toList();

          var onChanged = tmpEnabled && !locked
              ? (value) {
                  if (value != null) {
                    () async {
                      await model.setTemporaryPasswordLength(value.toString());
                      await model.updatePasswordModel();
                    }();
                  }
                }
              : null;
          List<Widget> lengthRadios = ['6', '8', '10']
              .map((value) => GestureDetector(
                    child: Row(
                      children: [
                        Radio(
                            value: value,
                            groupValue: model.temporaryPasswordLength,
                            onChanged: onChanged),
                        Text(
                          value,
                          style: TextStyle(
                              color: disabledTextColor(
                                  context, onChanged != null)),
                        ),
                      ],
                    ).paddingOnly(right: 10),
                    onTap: () => onChanged?.call(value),
                  ))
              .toList();

          final isOptFixedNumOTP =
              isOptionFixed(kOptionAllowNumericOneTimePassword);
          final isNumOPTChangable = !isOptFixedNumOTP && tmpEnabled && !locked;
          final numericOneTimePassword = GestureDetector(
            child: InkWell(
                child: Row(
              children: [
                Checkbox(
                        value: model.allowNumericOneTimePassword,
                        onChanged: isNumOPTChangable
                            ? (bool? v) {
                                model.switchAllowNumericOneTimePassword();
                              }
                            : null)
                    .marginOnly(right: 5),
                Expanded(
                    child: Text(
                  translate('Numeric one-time password'),
                  style: TextStyle(
                      color: disabledTextColor(context, isNumOPTChangable)),
                ))
              ],
            )),
            onTap: isNumOPTChangable
                ? () => model.switchAllowNumericOneTimePassword()
                : null,
          ).marginOnly(left: _kContentHSubMargin - 5);

          final modeKeys = <String>[
            'password',
            'click',
            defaultOptionApproveMode
          ];
          final modeValues = [
            translate('Accept sessions via password'),
            translate('Accept sessions via click'),
            translate('Accept sessions via both'),
          ];
          var modeInitialKey = model.approveMode;
          if (!modeKeys.contains(modeInitialKey)) {
            modeInitialKey = defaultOptionApproveMode;
          }
          final usePassword = model.approveMode != 'click';

          final isApproveModeFixed = isOptionFixed(kOptionApproveMode);
          if (CenterTheme.active(context)) {
            return CenterGroup(centerLabel('连接验证', 'Connection verification'), [
              CenterRow(
                  centerLabel('接受连接的方式', 'Accept connections via'),
                  CenterSelect(
                      {
                        defaultOptionApproveMode:
                            centerLabel('密码或手动确认', modeValues[2]),
                        'click': centerLabel('仅手动确认', modeValues[1]),
                        'password': centerLabel('仅密码', modeValues[0])
                      },
                      modeInitialKey,
                      locked || isApproveModeFixed
                          ? null
                          : (key) => model.setApproveMode(key))),
              if (usePassword) ...[
                CenterRow(
                    centerLabel('密码类型', 'Password type'),
                    CenterSelect({
                      kUseTemporaryPassword:
                          centerLabel('仅临时验证码', passwordValues[0]),
                      kUsePermanentPassword:
                          centerLabel('仅固定密码', passwordValues[1]),
                      kUseBothPasswords: centerLabel('两者均可', passwordValues[2])
                    }, model.verificationMethod,
                        locked ? null : selectPassword)),
                if (tmpEnabled) ...[
                  CenterRow(
                      centerLabel(
                          '临时验证码长度', translate('One-time password length')),
                      CenterSelect({
                        for (final n in ['6', '8', '10'])
                          n: centerLabel('$n 位', n)
                      }, model.temporaryPasswordLength, onChanged)),
                  CenterSwitch(
                      centerLabel(
                          '仅使用数字', translate('Numeric one-time password')),
                      model.allowNumericOneTimePassword,
                      isNumOPTChangable
                          ? (_) => model.switchAllowNumericOneTimePassword()
                          : null),
                ],
                if (permEnabled && !isChangePermanentPasswordDisabled())
                  CenterRow(
                      centerLabel('固定密码', translate('Permanent Password')),
                      OutlinedButton(
                          onPressed: locked ? null : () => setPasswordDialog(),
                          child: Text(centerLabel(
                              '设置密码', translate('Set permanent password'))))),
              ],
              tfa()
            ]);
          }
          return _Card(title: 'Password', children: [
            ComboBox(
              enabled: !locked && !isApproveModeFixed,
              keys: modeKeys,
              values: modeValues,
              initialKey: modeInitialKey,
              onChanged: (key) => model.setApproveMode(key),
            ).marginOnly(left: _kContentHMargin),
            if (usePassword) radios[0],
            if (usePassword)
              _SubLabeledWidget(
                  context,
                  'One-time password length',
                  Row(
                    children: [
                      ...lengthRadios,
                    ],
                  ),
                  enabled: tmpEnabled && !locked),
            if (usePassword) numericOneTimePassword,
            if (usePassword) radios[1],
            if (usePassword && !isChangePermanentPasswordDisabled())
              _SubButton('Set permanent password', setPasswordDialog,
                  permEnabled && !locked),
            // if (usePassword)
            //   hide_cm(!locked).marginOnly(left: _kContentHSubMargin - 6),
            if (usePassword) radios[2],
          ]);
        })));
  }

  Widget more(BuildContext context) {
    bool enabled = !locked;
    return _Card(
        title: CenterTheme.active(context)
            ? centerLabel('访问限制', translate('Security'))
            : 'Security',
        children: [
          shareRdp(context, enabled),
          _OptionCheckBox(context, 'Deny LAN discovery', 'enable-lan-discovery',
              reverse: true, enabled: enabled),
          ...directIp(context),
          ipList(kOptionWhitelist),
          ipList(kOptionIpBlacklist),
          idWhitelist(),
          ...autoDisconnect(context),
          _OptionCheckBox(context, 'keep-awake-during-incoming-sessions-label',
              kOptionKeepAwakeDuringIncomingSessions,
              reverse: false, enabled: enabled),
          if (bind.mainIsInstalled())
            _OptionCheckBox(context, 'allow-only-conn-window-open-tip',
                'allow-only-conn-window-open',
                reverse: false, enabled: enabled),
          if (bind.mainIsInstalled() && !isUnlockPinDisabled()) unlockPin()
        ]);
  }

  shareRdp(BuildContext context, bool enabled) {
    onChanged(bool b) async {
      await bind.mainSetShareRdp(enable: b);
      setState(() {});
    }

    bool value = bind.mainIsShareRdp();
    if (CenterTheme.active(context))
      return Offstage(
          offstage: !(isWindows && bind.mainIsInstalled()),
          child: CenterSwitch(translate('Enable RDP session sharing'), value,
              enabled ? onChanged : null));
    return Offstage(
      offstage: !(isWindows && bind.mainIsInstalled()),
      child: GestureDetector(
          child: Row(
            children: [
              Checkbox(
                      value: value,
                      onChanged: enabled ? (_) => onChanged(!value) : null)
                  .marginOnly(right: 5),
              Expanded(
                child: Text(translate('Enable RDP session sharing'),
                    style:
                        TextStyle(color: disabledTextColor(context, enabled))),
              )
            ],
          ).marginOnly(left: _kCheckBoxLeftMargin),
          onTap: enabled ? () => onChanged(!value) : null),
    );
  }

  List<Widget> directIp(BuildContext context) {
    TextEditingController controller = TextEditingController();
    update(bool v) => setState(() {});
    RxBool applyEnabled = false.obs;
    return [
      _OptionCheckBox(context, 'Enable direct IP access', kOptionDirectServer,
          update: update, enabled: !locked),
      () {
        // Simple temp wrapper for PR check
        tmpWrapper() {
          bool enabled = option2bool(kOptionDirectServer,
              bind.mainGetOptionSync(key: kOptionDirectServer));
          if (!enabled) applyEnabled.value = false;
          controller.text =
              bind.mainGetOptionSync(key: kOptionDirectAccessPort);
          final isOptFixed = isOptionFixed(kOptionDirectAccessPort);
          return Offstage(
            offstage: !enabled,
            child: _SubLabeledWidget(
              context,
              'Port',
              Row(children: [
                SizedBox(
                  width: 95,
                  child: TextField(
                    controller: controller,
                    enabled: enabled && !locked && !isOptFixed,
                    onChanged: (_) => applyEnabled.value = true,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(
                          r'^([0-9]|[1-9]\d|[1-9]\d{2}|[1-9]\d{3}|[1-5]\d{4}|6[0-4]\d{3}|65[0-4]\d{2}|655[0-2]\d|6553[0-5])$')),
                    ],
                    decoration: const InputDecoration(
                      hintText: '21118',
                      contentPadding:
                          EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                    ),
                  ).workaroundFreezeLinuxMint().marginOnly(right: 15),
                ),
                Obx(() => ElevatedButton(
                      onPressed: applyEnabled.value &&
                              enabled &&
                              !locked &&
                              !isOptFixed
                          ? () async {
                              applyEnabled.value = false;
                              await bind.mainSetOption(
                                  key: kOptionDirectAccessPort,
                                  value: controller.text);
                            }
                          : null,
                      child: Text(
                        translate('Apply'),
                      ),
                    ))
              ]),
              enabled: enabled && !locked && !isOptFixed,
            ),
          );
        }

        return tmpWrapper();
      }(),
    ];
  }

  Widget _listEditor(
          String label, String tip, RxBool active, VoidCallback? edit) =>
      Tooltip(
          message: translate(tip),
          child: Obx(() => CenterRow(
              label,
              OutlinedButton(
                  onPressed: edit,
                  child: Text(centerLabel('编辑', translate('Edit')))),
              note: active.value
                  ? centerLabel('已启用', translate('Enabled'))
                  : null)));
  Widget ipList(String option) {
    final isBlacklist = option == kOptionIpBlacklist;
    bool enabled = !locked;
    // Simple temp wrapper for PR check
    tmpWrapper() {
      RxBool hasEntries = ipListNotEmpty(option).obs;
      update() async {
        hasEntries.value = ipListNotEmpty(option);
      }

      onChanged(bool? checked) async {
        changeIpList(option, callback: update);
      }

      final isOptFixed = isOptionFixed(option);
      if (CenterTheme.active(context))
        return _listEditor(
            isBlacklist
                ? centerLabel('IP 黑名单', translate('Use IP blacklisting'))
                : centerLabel('IP 白名单', translate('Use IP Whitelisting')),
            isBlacklist ? 'ip_blacklist_tip' : 'whitelist_tip',
            hasEntries,
            enabled && !isOptFixed ? () => onChanged(!hasEntries.value) : null);
      return GestureDetector(
        child: Tooltip(
          message:
              translate(isBlacklist ? 'ip_blacklist_tip' : 'whitelist_tip'),
          child: Obx(() => Row(
                children: [
                  Checkbox(
                          value: hasEntries.value,
                          onChanged: enabled && !isOptFixed ? onChanged : null)
                      .marginOnly(right: 5),
                  Offstage(
                    offstage: !hasEntries.value,
                    child: MouseRegion(
                      child: const Icon(Icons.warning_amber_rounded,
                              color: Color.fromARGB(255, 255, 204, 0))
                          .marginOnly(right: 5),
                      cursor: SystemMouseCursors.click,
                    ),
                  ),
                  Expanded(
                      child: Text(
                    translate(isBlacklist
                        ? 'Use IP blacklisting'
                        : 'Use IP Whitelisting'),
                    style:
                        TextStyle(color: disabledTextColor(context, enabled)),
                  ))
                ],
              )),
        ),
        onTap: enabled
            ? () {
                onChanged(!hasEntries.value);
              }
            : null,
      ).marginOnly(left: _kCheckBoxLeftMargin);
    }

    return tmpWrapper();
  }

  Widget idWhitelist() {
    bool enabled = !locked;
    RxBool hasIdWhitelist = idWhitelistNotEmpty().obs;
    update() async {
      hasIdWhitelist.value = idWhitelistNotEmpty();
    }

    onChanged(bool? checked) async {
      changeIdWhiteList(callback: update);
    }

    final isOptFixed = isOptionFixed(kOptionIdWhitelist);
    if (CenterTheme.active(context))
      return _listEditor(
          centerLabel('ID 白名单', translate('Use ID whitelisting')),
          'id_whitelist_tip',
          hasIdWhitelist,
          enabled && !isOptFixed
              ? () => onChanged(!hasIdWhitelist.value)
              : null);
    return GestureDetector(
      child: Tooltip(
        message: translate('id_whitelist_tip'),
        child: Obx(() => Row(
              children: [
                Checkbox(
                        value: hasIdWhitelist.value,
                        onChanged: enabled && !isOptFixed ? onChanged : null)
                    .marginOnly(right: 5),
                Offstage(
                  offstage: !hasIdWhitelist.value,
                  child: MouseRegion(
                    child: const Icon(Icons.warning_amber_rounded,
                            color: Color.fromARGB(255, 255, 204, 0))
                        .marginOnly(right: 5),
                    cursor: SystemMouseCursors.click,
                  ),
                ),
                Expanded(
                    child: Text(
                  translate('Use ID whitelisting'),
                  style: TextStyle(color: disabledTextColor(context, enabled)),
                ))
              ],
            )),
      ),
      onTap: enabled
          ? () {
              onChanged(!hasIdWhitelist.value);
            }
          : null,
    ).marginOnly(left: _kCheckBoxLeftMargin);
  }

  Widget hide_cm(bool enabled) {
    return ChangeNotifierProvider.value(
        value: gFFI.serverModel,
        child: Consumer<ServerModel>(builder: (context, model, child) {
          final enableHideCm = model.approveMode == 'password' &&
              model.verificationMethod == kUsePermanentPassword;
          onHideCmChanged(bool? b) {
            if (b != null) {
              bind.mainSetOption(
                  key: 'allow-hide-cm', value: bool2option('allow-hide-cm', b));
            }
          }

          return Tooltip(
              message: enableHideCm ? "" : translate('hide_cm_tip'),
              child: GestureDetector(
                onTap:
                    enableHideCm ? () => onHideCmChanged(!model.hideCm) : null,
                child: Row(
                  children: [
                    Checkbox(
                            value: model.hideCm,
                            onChanged: enabled && enableHideCm
                                ? onHideCmChanged
                                : null)
                        .marginOnly(right: 5),
                    Expanded(
                      child: Text(
                        translate('Hide connection management window'),
                        style: TextStyle(
                            color: disabledTextColor(
                                context, enabled && enableHideCm)),
                      ),
                    ),
                  ],
                ),
              ));
        }));
  }

  List<Widget> autoDisconnect(BuildContext context) {
    TextEditingController controller = TextEditingController();
    update(bool v) => setState(() {});
    RxBool applyEnabled = false.obs;
    return [
      _OptionCheckBox(
          context, 'auto_disconnect_option_tip', kOptionAllowAutoDisconnect,
          update: update, enabled: !locked),
      () {
        bool enabled = option2bool(kOptionAllowAutoDisconnect,
            bind.mainGetOptionSync(key: kOptionAllowAutoDisconnect));
        if (!enabled) applyEnabled.value = false;
        controller.text =
            bind.mainGetOptionSync(key: kOptionAutoDisconnectTimeout);
        final isOptFixed = isOptionFixed(kOptionAutoDisconnectTimeout);
        return Offstage(
          offstage: !enabled,
          child: _SubLabeledWidget(
            context,
            'Timeout in minutes',
            Row(children: [
              SizedBox(
                width: 95,
                child: TextField(
                  controller: controller,
                  enabled: enabled && !locked && !isOptFixed,
                  onChanged: (_) => applyEnabled.value = true,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(
                        r'^([0-9]|[1-9]\d|[1-9]\d{2}|[1-9]\d{3}|[1-5]\d{4}|6[0-4]\d{3}|65[0-4]\d{2}|655[0-2]\d|6553[0-5])$')),
                  ],
                  decoration: const InputDecoration(
                    hintText: '10',
                    contentPadding:
                        EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                  ),
                ).workaroundFreezeLinuxMint().marginOnly(right: 15),
              ),
              Obx(() => ElevatedButton(
                    onPressed:
                        applyEnabled.value && enabled && !locked && !isOptFixed
                            ? () async {
                                applyEnabled.value = false;
                                await bind.mainSetOption(
                                    key: kOptionAutoDisconnectTimeout,
                                    value: controller.text);
                              }
                            : null,
                    child: Text(
                      translate('Apply'),
                    ),
                  ))
            ]),
            enabled: enabled && !locked && !isOptFixed,
          ),
        );
      }(),
    ];
  }

  Widget unlockPin() {
    bool enabled = !locked;
    RxString unlockPin = bind.mainGetUnlockPin().obs;
    update() async {
      unlockPin.value = bind.mainGetUnlockPin();
    }

    onChanged(bool? checked) async {
      changeUnlockPinDialog(unlockPin.value, update);
    }

    final isOptFixed = isOptionFixed(kOptionWhitelist);
    if (CenterTheme.active(context)) {
      return Obx(() => CenterSwitch(translate('Unlock with PIN'),
          unlockPin.isNotEmpty, enabled && !isOptFixed ? onChanged : null));
    }
    return GestureDetector(
      child: Obx(() => Row(
            children: [
              Checkbox(
                      value: unlockPin.isNotEmpty,
                      onChanged: enabled && !isOptFixed ? onChanged : null)
                  .marginOnly(right: 5),
              Expanded(
                  child: Text(
                translate('Unlock with PIN'),
                style: TextStyle(color: disabledTextColor(context, enabled)),
              ))
            ],
          )),
      onTap: enabled
          ? () {
              onChanged(!unlockPin.isNotEmpty);
            }
          : null,
    ).marginOnly(left: _kCheckBoxLeftMargin);
  }
}

class _Network extends StatefulWidget {
  const _Network({Key? key}) : super(key: key);

  @override
  State<_Network> createState() => _NetworkState();
}

class _NetworkState extends State<_Network> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  bool locked = !isWeb && bind.mainIsInstalled();

  final scrollController = ScrollController();
  final _configPortal = OverlayPortalController();
  Widget? _config;
  bool _loading = false;
  void _closeConfig(bool saved) {
    _configPortal.hide();
    _config = null;
    if (saved && mounted) setState(() {});
  }

  Future<void> _configure({required bool proxy}) async {
    if (locked || _loading || _configPortal.isShowing) return;
    _loading = true;
    try {
      final form = proxy
          ? CenterNetworkDialog.proxy(await bind.mainGetSocks(),
              onClose: _closeConfig)
          : CenterNetworkDialog.servers(
              ServerConfig.fromOptions(jsonDecode(await bind.mainGetOptions())),
              onClose: _closeConfig);
      if (!mounted || locked) return;
      _config = form;
      _configPortal.show();
    } catch (_) {
      if (mounted) showToast(translate('Failed'));
    } finally {
      _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final content = ListView(controller: scrollController, children: [
      _lock(locked, 'Unlock Network Settings', () {
        locked = false;
        setState(() => {});
      }),
      preventMouseKeyBuilder(
        block: locked,
        child: Opacity(
            opacity: CenterTheme.active(context) && locked ? 0.62 : 1,
            child: network(context)),
      ),
    ]).marginOnly(
        bottom: CenterTheme.active(context) ? 0 : _kListViewBottomMargin);
    if (!CenterTheme.active(context)) return content;
    return OverlayPortal(
        controller: _configPortal,
        overlayChildBuilder: (_) => _config ?? const SizedBox.shrink(),
        child: content);
  }

  Widget network(BuildContext context) {
    final hideServer =
        bind.mainGetBuildinOption(key: kOptionHideServerSetting) == 'Y';
    final hideProxy =
        isWeb || bind.mainGetBuildinOption(key: kOptionHideProxySetting) == 'Y';
    final hideWebSocket = isWeb ||
        bind.mainGetBuildinOption(key: kOptionHideWebSocketSetting) == 'Y';

    if (CenterTheme.active(context)) {
      final canShowGeneral =
          DesktopSettingPage.tabKeys.contains(SettingsTabKey.general);
      final server = locked || hideServer
          ? ''
          : bind.mainGetOptionSync(key: 'custom-rendezvous-server');
      Widget configure(VoidCallback action) => OutlinedButton(
          onPressed: locked ? null : action,
          child: Text(centerLabel('配置', translate('Configure'))));
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!hideServer || !hideProxy)
          CenterGroup(centerLabel('服务器', 'Servers'), [
            if (!hideServer)
              CenterRow(centerLabel('ID 与中继服务器', translate('ID/Relay Server')),
                  configure(() => _configure(proxy: false)),
                  note: server.isNotEmpty
                      ? server
                      : centerLabel(
                          'ID 服务器、中继服务器、API 服务器及公钥', 'ID, relay, API and key')),
            if (!hideProxy)
              CenterRow(centerLabel('代理服务器', 'Proxy server'),
                  configure(() => _configure(proxy: true)),
                  note: 'SOCKS5 / HTTP(S)'),
          ]),
        if (canShowGeneral)
          const _General(section: SettingsTabKey.network)
        else if (!hideWebSocket)
          CenterGroup(centerLabel('连接方式', 'Connection methods'), [
            _OptionCheckBox(context, 'Use WebSocket', kOptionAllowWebSocket),
          ]),
        if (!hideServer || !hideProxy || !hideWebSocket)
          futureBuilder(
              future: bind.mainIsUsingPublicServer(),
              hasData: (isPublic) {
                if (isPublic) return const SizedBox.shrink();
                return CenterGroup(centerLabel('高级选项', 'Advanced'), [
                  Tooltip(
                      message: translate('allow-insecure-tls-fallback-tip'),
                      child: _OptionCheckBox(
                          context,
                          'Allow insecure TLS fallback',
                          kOptionAllowInsecureTLSFallback)),
                  if (!bind.isOutgoingOnly())
                    Tooltip(
                        message:
                            '${translate('disable-udp-tip')}\n\n${translate('server-oss-not-support-tip')}',
                        child: CenterSwitch(
                            translate('Disable UDP'),
                            bind.mainGetOptionSync(key: kOptionDisableUdp) ==
                                'Y',
                            locked || isOptionFixed(kOptionDisableUdp)
                                ? null
                                : (value) async {
                                    await bind.mainSetOption(
                                        key: kOptionDisableUdp,
                                        value: value ? 'Y' : 'N');
                                    if (mounted) setState(() {});
                                  })),
                ]);
              }),
        Text(
            centerLabel('如需始终通过中继连接某台设备，请在该设备的更多菜单中设置。',
                'Set a per-device relay preference in its menu.'),
            style: TextStyle(fontSize: 12, color: context.subtle)),
      ]);
    }
    if (hideServer && hideProxy && hideWebSocket) {
      return Offstage();
    }

    // Helper function to create network setting ListTiles
    Widget listTile({
      required IconData icon,
      required String title,
      VoidCallback? onTap,
      Widget? trailing,
      bool showTooltip = false,
      String tooltipMessage = '',
    }) {
      final titleWidget = showTooltip
          ? Row(
              children: [
                Tooltip(
                  waitDuration: Duration(milliseconds: 1000),
                  message: translate(tooltipMessage),
                  child: Row(
                    children: [
                      Text(
                        translate(title),
                        style: TextStyle(fontSize: _kContentFontSize),
                      ),
                      SizedBox(width: 5),
                      Icon(
                        Icons.help_outline,
                        size: 14,
                        color: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.color
                            ?.withOpacity(0.7),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : Text(
              translate(title),
              style: TextStyle(fontSize: _kContentFontSize),
            );

      return ListTile(
        leading: Icon(icon, color: _accentColor),
        title: titleWidget,
        enabled: !locked,
        onTap: onTap,
        trailing: trailing,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        contentPadding: EdgeInsets.symmetric(horizontal: 16),
        minLeadingWidth: 0,
        horizontalTitleGap: 10,
      );
    }

    Widget switchWidget(IconData icon, String title, String tooltipMessage,
            String optionKey) =>
        listTile(
          icon: icon,
          title: title,
          showTooltip: true,
          tooltipMessage: tooltipMessage,
          trailing: Switch(
            value: mainGetBoolOptionSync(optionKey),
            onChanged: locked || isOptionFixed(optionKey)
                ? null
                : (value) {
                    mainSetBoolOption(optionKey, value);
                    setState(() {});
                  },
          ),
        );

    final outgoingOnly = bind.isOutgoingOnly();

    final divider = const Divider(height: 1, indent: 16, endIndent: 16);
    return _Card(
      title: 'Network',
      children: [
        Container(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!hideServer)
                listTile(
                  icon: Icons.dns_outlined,
                  title: 'ID/Relay Server',
                  onTap: () => showServerSettings(gFFI.dialogManager, setState),
                ),
              if (!hideProxy && !hideServer) divider,
              if (!hideProxy)
                listTile(
                  icon: Icons.network_ping_outlined,
                  title: 'Socks5/Http(s) Proxy',
                  onTap: changeSocks5Proxy,
                ),
              if (!hideWebSocket && (!hideServer || !hideProxy)) divider,
              if (!hideWebSocket)
                switchWidget(
                    Icons.web_asset_outlined,
                    'Use WebSocket',
                    '${translate('websocket_tip')}\n\n${translate('server-oss-not-support-tip')}',
                    kOptionAllowWebSocket),
              if (!isWeb)
                futureBuilder(
                  future: bind.mainIsUsingPublicServer(),
                  hasData: (isUsingPublicServer) {
                    if (isUsingPublicServer) {
                      return Offstage();
                    } else {
                      return Column(
                        children: [
                          if (!hideServer || !hideProxy || !hideWebSocket)
                            divider,
                          switchWidget(
                              Icons.no_encryption_outlined,
                              'Allow insecure TLS fallback',
                              'allow-insecure-tls-fallback-tip',
                              kOptionAllowInsecureTLSFallback),
                          if (!outgoingOnly) divider,
                          if (!outgoingOnly)
                            listTile(
                              icon: Icons.lan_outlined,
                              title: 'Disable UDP',
                              showTooltip: true,
                              tooltipMessage:
                                  '${translate('disable-udp-tip')}\n\n${translate('server-oss-not-support-tip')}',
                              trailing: Switch(
                                value: bind.mainGetOptionSync(
                                        key: kOptionDisableUdp) ==
                                    'Y',
                                onChanged:
                                    locked || isOptionFixed(kOptionDisableUdp)
                                        ? null
                                        : (value) async {
                                            await bind.mainSetOption(
                                                key: kOptionDisableUdp,
                                                value: value ? 'Y' : 'N');
                                            setState(() {});
                                          },
                              ),
                            ),
                        ],
                      );
                    }
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

bool shouldShowKeyboardModeSetting() {
  if (isWeb) return true;
  final supportedInputSources = bind.mainSupportedInputSource();
  if (supportedInputSources.isEmpty) return false;
  try {
    final sources = jsonDecode(supportedInputSources);
    return sources is List &&
        sources.any((source) =>
            source is List &&
            source.isNotEmpty &&
            source.first != 'Input source 2');
  } on FormatException catch (e) {
    debugPrint('Failed to decode supported input sources: $e');
    return false;
  }
}

class _Display extends StatefulWidget {
  final SettingsTabKey section;
  const _Display({Key? key, this.section = SettingsTabKey.display})
      : super(key: key);

  @override
  State<_Display> createState() => _DisplayState();
}

class _DisplayState extends State<_Display> {
  @override
  Widget build(BuildContext context) {
    if (CenterTheme.active(context)) {
      final section = widget.section;
      final showGeneral =
          DesktopSettingPage.tabKeys.contains(SettingsTabKey.general);
      final defaults = otherDefaultSettings();
      final defaultLabels = {
        for (final option in defaults) option.$2: option.$1
      };
      List<Widget> orderedRows(Iterable<String> keys) => [
            for (final key in keys)
              if (defaultLabels[key] case final label?) otherRow(label, key)
          ];
      final options = [
        for (final (label, key) in defaults)
          if (_sectionFor(key) == section) otherRow(label, key)
      ];
      return ListView(padding: const EdgeInsets.only(bottom: 22), children: [
        if (section == SettingsTabKey.display) ...[
          CenterGroup(centerLabel('画质与编码', 'Image quality & codec'), [
            imageQuality(context),
            if (bind.mainGetUserDefaultOption(key: kOptionImageQuality) ==
                kRemoteImageQualityCustom)
              customImageQualitySetting(),
            codec(context),
            if (showGeneral && (bind.mainHasHwcodec() || bind.mainHasVram()))
              _OptionCheckBox(
                  context, 'Enable hardware codec', kOptionEnableHwcodec,
                  update: (enabled) {
                if (enabled) bind.mainCheckHwcodec();
              }),
            if (showGeneral && !bind.isOutgoingOnly())
              _OptionCheckBox(context, 'Adaptive bitrate', kOptionEnableAbr),
            otherRow('True color (4:4:4)', kOptionI444),
          ]),
          CenterGroup(centerLabel('缩放与显示', 'Scaling & display'), [
            viewStyle(context),
            if (bind.mainGetUserDefaultOption(key: kOptionViewStyle) ==
                kRemoteViewStyleOriginal)
              scrollStyle(context),
            ...orderedRows(_displayOptions),
          ]),
          if (showGeneral && !bind.isOutgoingOnly())
            const _General(section: SettingsTabKey.display),
          privacyModeImpl(context),
          if (options.isNotEmpty)
            CenterGroup(
                centerLabel('更多显示选项', translate('Other Default Options')),
                options),
        ],
        if (section == SettingsTabKey.input) ...[
          CenterGroup(translate('Keyboard'), [
            if (shouldShowKeyboardModeSetting()) keyboardMode(),
            if (showGeneral) const _General(section: SettingsTabKey.input)
          ]),
          CenterGroup(centerLabel('鼠标', translate('Mouse')),
              [...orderedRows(_mouseOptions), trackpadSpeed(context)]),
        ],
        if (section == SettingsTabKey.audio)
          if (showGeneral)
            _General(section: section, sessionOptions: options)
          else
            CenterGroup(centerLabel('音频', translate('Audio')), options),
        if (section == SettingsTabKey.files) ...[
          CenterGroup(centerLabel('远程会话', 'Remote session'), [
            ...options,
            if (showGeneral) const _General(section: SettingsTabKey.files)
          ]),
          if (DesktopSettingPage.tabKeys.contains(SettingsTabKey.safety))
            CenterGroup(centerLabel('本机权限', 'Local permissions'), [
              CenterRow(
                  centerLabel('剪贴板与文件传输', 'Clipboard & file transfer'),
                  OutlinedButton(
                      onPressed: () =>
                          DesktopSettingPage.switch2page(SettingsTabKey.safety),
                      child: Text(centerLabel('前往安全设置', 'Security settings'))),
                  note: centerLabel('管理对方连接本机时可以进行的操作',
                      'Manage permissions for incoming sessions'))
            ])
        ],
      ]);
    }
    final scrollController = ScrollController();
    return ListView(controller: scrollController, children: [
      viewStyle(context),
      scrollStyle(context),
      imageQuality(context),
      codec(context),
      if (isDesktop) trackpadSpeed(context),
      if (shouldShowKeyboardModeSetting()) keyboardMode(),
      if (!isWeb) privacyModeImpl(context),
      other(context),
    ]).marginOnly(
        bottom: CenterTheme.active(context) ? 0 : _kListViewBottomMargin);
  }

  static const _displayOptions = {
    kOptionShowRemoteCursor,
    kOptionZoomCursor,
    kOptionShowQualityMonitor,
    kOptionCollapseToolbar,
    kKeyShowDisplaysAsIndividualWindows
  };
  Widget viewStyle(BuildContext context) {
    final isOptFixed = isOptionFixed(kOptionViewStyle);
    onChanged(String value) async {
      await bind.mainSetUserDefaultOption(key: kOptionViewStyle, value: value);
      setState(() {});
    }

    final groupValue = bind.mainGetUserDefaultOption(key: kOptionViewStyle);
    if (CenterTheme.active(context)) {
      return CenterRow(
          centerLabel('缩放方式', 'Scaling'),
          CenterChoices({
            kRemoteViewStyleOriginal:
                centerLabel('原始大小', translate('Scale original')),
            kRemoteViewStyleAdaptive:
                centerLabel('自适应', translate('Scale adaptive')),
          }, groupValue, isOptFixed ? null : onChanged));
    }
    return _Card(title: 'Default View Style', children: [
      _Radio(context,
          value: kRemoteViewStyleOriginal,
          groupValue: groupValue,
          label: 'Scale original',
          onChanged: isOptFixed ? null : onChanged),
      _Radio(context,
          value: kRemoteViewStyleAdaptive,
          groupValue: groupValue,
          label: 'Scale adaptive',
          onChanged: isOptFixed ? null : onChanged),
    ]);
  }

  Widget scrollStyle(BuildContext context) {
    final isOptFixed = isOptionFixed(kOptionScrollStyle);
    onChanged(String value) async {
      await bind.mainSetUserDefaultOption(
          key: kOptionScrollStyle, value: value);
      setState(() {});
    }

    final groupValue = bind.mainGetUserDefaultOption(key: kOptionScrollStyle);

    onEdgeScrollEdgeThicknessChanged(double value) async {
      await bind.mainSetUserDefaultOption(
          key: kOptionEdgeScrollEdgeThickness, value: value.round().toString());
      setState(() {});
    }

    if (CenterTheme.active(context))
      return Column(children: [
        CenterRow(
            centerLabel('滚动方式', translate('Default Scroll Style')),
            CenterSelect({
              kRemoteScrollStyleAuto:
                  centerLabel('自动滚动', translate('ScrollAuto')),
              kRemoteScrollStyleBar: centerLabel('滚动条', translate('Scrollbar')),
              kRemoteScrollStyleEdge:
                  centerLabel('边缘滚动', translate('ScrollEdge'))
            }, groupValue, isOptFixed ? null : onChanged)),
        if (groupValue == kRemoteScrollStyleEdge)
          EdgeThicknessControl(
            value: double.tryParse(bind.mainGetUserDefaultOption(
                    key: kOptionEdgeScrollEdgeThickness)) ??
                100.0,
            onChanged: isOptionFixed(kOptionEdgeScrollEdgeThickness)
                ? null
                : onEdgeScrollEdgeThicknessChanged,
          )
      ]);
    return _Card(title: 'Default Scroll Style', children: [
      _Radio(context,
          value: kRemoteScrollStyleAuto,
          groupValue: groupValue,
          label: 'ScrollAuto',
          onChanged: isOptFixed ? null : onChanged),
      _Radio(context,
          value: kRemoteScrollStyleBar,
          groupValue: groupValue,
          label: 'Scrollbar',
          onChanged: isOptFixed ? null : onChanged),
      if (!isWeb) ...[
        _Radio(context,
            value: kRemoteScrollStyleEdge,
            groupValue: groupValue,
            label: 'ScrollEdge',
            onChanged: isOptFixed ? null : onChanged),
        Offstage(
            offstage: groupValue != kRemoteScrollStyleEdge,
            child: EdgeThicknessControl(
              value: double.tryParse(bind.mainGetUserDefaultOption(
                      key: kOptionEdgeScrollEdgeThickness)) ??
                  100.0,
              onChanged: isOptionFixed(kOptionEdgeScrollEdgeThickness)
                  ? null
                  : onEdgeScrollEdgeThicknessChanged,
            )),
      ],
    ]);
  }

  Widget imageQuality(BuildContext context) {
    onChanged(String value) async {
      await bind.mainSetUserDefaultOption(
          key: kOptionImageQuality, value: value);
      setState(() {});
    }

    final isOptFixed = isOptionFixed(kOptionImageQuality);
    final groupValue = bind.mainGetUserDefaultOption(key: kOptionImageQuality);
    if (CenterTheme.active(context)) {
      return CenterRow(
          centerLabel('默认画质', 'Default quality'),
          CenterChoices({
            kRemoteImageQualityBest: centerLabel('优质', 'Good'),
            kRemoteImageQualityBalanced: centerLabel('均衡', 'Balanced'),
            kRemoteImageQualityLow: centerLabel('流畅', 'Fast'),
            kRemoteImageQualityCustom: translate('Custom'),
          }, groupValue, isOptFixed ? null : onChanged));
    }
    return _Card(title: 'Default Image Quality', children: [
      _Radio(context,
          value: kRemoteImageQualityBest,
          groupValue: groupValue,
          label: 'Good image quality',
          onChanged: isOptFixed ? null : onChanged),
      _Radio(context,
          value: kRemoteImageQualityBalanced,
          groupValue: groupValue,
          label: 'Balanced',
          onChanged: isOptFixed ? null : onChanged),
      _Radio(context,
          value: kRemoteImageQualityLow,
          groupValue: groupValue,
          label: 'Optimize reaction time',
          onChanged: isOptFixed ? null : onChanged),
      _Radio(context,
          value: kRemoteImageQualityCustom,
          groupValue: groupValue,
          label: 'Custom',
          onChanged: isOptFixed ? null : onChanged),
      Offstage(
        offstage: groupValue != kRemoteImageQualityCustom,
        child: customImageQualitySetting(),
      )
    ]);
  }

  Widget trackpadSpeed(BuildContext context) {
    final initSpeed =
        (int.tryParse(bind.mainGetUserDefaultOption(key: kKeyTrackpadSpeed)) ??
            kDefaultTrackpadSpeed);
    final curSpeed = SimpleWrapper(initSpeed);
    void onDebouncer(int v) {
      bind.mainSetUserDefaultOption(
          key: kKeyTrackpadSpeed, value: v.toString());
      // It's better to notify all sessions that the default speed is changed.
      // But it may also be ok to take effect in the next connection.
    }

    if (CenterTheme.active(context))
      return CenterRow(
          centerLabel('触控板速度', translate('Default trackpad speed')),
          SizedBox(
              width: context.narrow ? 232 : 320,
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                      width: 320,
                      child: TrackpadSpeedWidget(
                          value: curSpeed, onDebouncer: onDebouncer)))));
    return _Card(title: 'Default trackpad speed', children: [
      TrackpadSpeedWidget(
        value: curSpeed,
        onDebouncer: onDebouncer,
      ),
    ]);
  }

  Widget keyboardMode() {
    Future<void> changeMode(String mode) async {
      await bind.mainSetUserDefaultOption(
          key: kOptionKeyboardMode, value: mode);
      if (mounted) setState(() {});
    }

    if (CenterTheme.active(context))
      return CenterRow(
          centerLabel('键盘模式', translate('Keyboard mode')),
          CenterSelect({
            kKeyMapMode: centerLabel('映射模式', translate('Map mode')),
            kKeyTranslateMode: centerLabel('翻译模式', translate('Translate mode')),
            kKeyLegacyMode: centerLabel('传统模式', translate('Legacy mode'))
          }, bind.mainGetUserDefaultOption(key: kOptionKeyboardMode),
              isOptionFixed(kOptionKeyboardMode) ? null : changeMode));
    return _Card(title: 'Keyboard mode', children: [
      ComboBox(
        keys: [kKeyMapMode, kKeyTranslateMode, kKeyLegacyMode],
        values: [
          translate('Map mode'),
          translate('Translate mode'),
          translate('Legacy mode'),
        ],
        initialKey: bind.mainGetUserDefaultOption(key: kOptionKeyboardMode),
        enabled: !isOptionFixed(kOptionKeyboardMode),
        onChanged: changeMode,
      ).marginOnly(left: _kContentHMargin),
    ]);
  }

  Widget codec(BuildContext context) {
    onChanged(String value) async {
      await bind.mainSetUserDefaultOption(
          key: kOptionCodecPreference, value: value);
      setState(() {});
    }

    final groupValue =
        bind.mainGetUserDefaultOption(key: kOptionCodecPreference);
    final options = {
      'auto': translate('Auto'),
      'vp8': 'VP8',
      'vp9': 'VP9',
      'av1': 'AV1'
    };
    var hwRadios = [];
    final isOptFixed = isOptionFixed(kOptionCodecPreference);
    try {
      final Map codecsJson = jsonDecode(bind.mainSupportedHwdecodings());
      final h264 = codecsJson['h264'] ?? false;
      final h265 = codecsJson['h265'] ?? false;
      if (h264) {
        options['h264'] = 'H.264';
        hwRadios.add(_Radio(context,
            value: 'h264',
            groupValue: groupValue,
            label: 'H264',
            onChanged: isOptFixed ? null : onChanged));
      }
      if (h265) {
        options['h265'] = 'H.265';
        hwRadios.add(_Radio(context,
            value: 'h265',
            groupValue: groupValue,
            label: 'H265',
            onChanged: isOptFixed ? null : onChanged));
      }
    } catch (e) {
      debugPrint("failed to parse supported hwdecodings, err=$e");
    }
    if (CenterTheme.active(context)) {
      return CenterRow(
          centerLabel('首选编码', 'Preferred codec'),
          CenterSelect(
              options,
              options.containsKey(groupValue) ? groupValue : 'auto',
              isOptFixed ? null : onChanged),
          note: centerLabel(
              '可用编码取决于设备支持', 'Available codecs depend on hardware support'));
    }
    return _Card(title: 'Default Codec', children: [
      _Radio(context,
          value: 'auto',
          groupValue: groupValue,
          label: 'Auto',
          onChanged: isOptFixed ? null : onChanged),
      _Radio(context,
          value: 'vp8',
          groupValue: groupValue,
          label: 'VP8',
          onChanged: isOptFixed ? null : onChanged),
      _Radio(context,
          value: 'vp9',
          groupValue: groupValue,
          label: 'VP9',
          onChanged: isOptFixed ? null : onChanged),
      _Radio(context,
          value: 'av1',
          groupValue: groupValue,
          label: 'AV1',
          onChanged: isOptFixed ? null : onChanged),
      ...hwRadios,
    ]);
  }

  Widget privacyModeImpl(BuildContext context) {
    final supportedPrivacyModeImpls = bind.mainSupportedPrivacyModeImpls();
    late final List<dynamic> privacyModeImpls;
    try {
      privacyModeImpls = jsonDecode(supportedPrivacyModeImpls);
    } catch (e) {
      debugPrint('failed to parse supported privacy mode impls, err=$e');
      return Offstage();
    }
    if (privacyModeImpls.length < 2) {
      return Offstage();
    }

    final key = 'privacy-mode-impl-key';
    onChanged(String value) async {
      await bind.mainSetOption(key: key, value: value);
      setState(() {});
    }

    String groupValue = bind.mainGetOptionSync(key: key);
    if (groupValue.isEmpty) {
      groupValue = bind.mainDefaultPrivacyModeImpl();
    }
    return _Card(
      title: 'Privacy mode',
      children: privacyModeImpls.map((impl) {
        final d = impl as List<dynamic>;
        return _Radio(context,
            value: d[0] as String,
            groupValue: groupValue,
            label: d[1] as String,
            onChanged: onChanged);
      }).toList(),
    );
  }

  Widget otherRow(String label, String key) {
    final value = getOtherDefaultSettingOption(key) == 'Y';
    final isOptFixed = isOtherDefaultSettingReadOnly(key);
    onChanged(bool b) async {
      await setOtherDefaultSettingOption(
        key,
        b ? 'Y' : (key == kOptionEnableFileCopyPaste ? 'N' : defaultOptionNo),
      );
      setState(() {});
    }

    if (CenterTheme.active(context)) {
      return _settingSwitch(label, value, isOptFixed ? null : onChanged);
    }
    return GestureDetector(
        child: Row(
          children: [
            Checkbox(
                    value: value,
                    onChanged: isOptFixed ? null : (_) => onChanged(!value))
                .marginOnly(right: 5),
            Expanded(
              child: Text(translate(label)),
            )
          ],
        ).marginOnly(left: _kCheckBoxLeftMargin),
        onTap: isOptFixed ? null : () => onChanged(!value));
  }

  static const _mouseOptions = {
    kKeyReverseMouseWheel,
    kOptionSwapLeftRightMouse,
    kOptionFollowRemoteCursor,
    kOptionFollowRemoteWindow
  };

  // Ordered rows are rendered by their group, not the list of additional defaults.
  SettingsTabKey? _sectionFor(String key) {
    if (_displayOptions.contains(key) ||
        key == kOptionI444 ||
        _mouseOptions.contains(key)) return null;
    if (key == kOptionDisableAudio) return SettingsTabKey.audio;
    if (const {
      kOptionEnableFileCopyPaste,
      kOptionDisableClipboard,
      kOptionAllowTerminalClipboardWrite
    }.contains(key)) return SettingsTabKey.files;
    return SettingsTabKey.display;
  }

  Widget other(BuildContext context) =>
      _Card(title: 'Other Default Options', children: [
        for (final (label, key) in otherDefaultSettings()) otherRow(label, key)
      ]);
}

class _Account extends StatefulWidget {
  const _Account({Key? key}) : super(key: key);

  @override
  State<_Account> createState() => _AccountState();
}

class _AccountState extends State<_Account> {
  @override
  Widget build(BuildContext context) {
    final scrollController = ScrollController();
    if (CenterTheme.active(context))
      return ListView(children: [
        Obx(() {
          final loggedIn = gFFI.userModel.userName.value.isNotEmpty;
          return CenterGroup(centerLabel('账号', translate('Account')), [
            CenterRow(
                loggedIn
                    ? gFFI.userModel.accountLabelWithHandle
                    : centerLabel('尚未登录', 'Not signed in'),
                OutlinedButton(
                    onPressed: () {
                      if (loggedIn) {
                        logOutConfirmDialog();
                      } else {
                        loginDialog();
                      }
                    },
                    child: Text(translate(loggedIn ? 'Logout' : 'Login'))),
                note: loggedIn
                    ? null
                    : centerLabel('账号功能取决于所连接的 API 服务。',
                        'Account features depend on the configured API server.')),
            if (loggedIn) useInfo()
          ]);
        })
      ]);
    return ListView(
      controller: scrollController,
      children: [
        _Card(title: 'Account', children: [accountAction(), useInfo()]),
      ],
    ).marginOnly(
        bottom: CenterTheme.active(context) ? 0 : _kListViewBottomMargin);
  }

  Widget accountAction() {
    return Obx(() => _Button(
        gFFI.userModel.userName.value.isEmpty
            ? 'Login'
            : '${translate('Logout')} (${gFFI.userModel.accountLabelWithHandle})',
        () => {
              gFFI.userModel.userName.value.isEmpty
                  ? loginDialog()
                  : logOutConfirmDialog()
            }));
  }

  Widget useInfo() {
    return Obx(() => Offstage(
          offstage: gFFI.userModel.userName.value.isEmpty,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Builder(builder: (context) {
              final avatarWidget = _buildUserAvatar();
              return Row(
                children: [
                  if (avatarWidget != null) avatarWidget,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          gFFI.userModel.displayNameOrUserName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        SelectionArea(
                          child: Text(
                            '@${gFFI.userModel.userName.value}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color:
                                  Theme.of(context).textTheme.bodySmall?.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }),
          ),
        )).marginOnly(left: 18, top: 16);
  }

  Widget? _buildUserAvatar() {
    // Resolve relative avatar path at display time
    final avatar =
        bind.mainResolveAvatarUrl(avatar: gFFI.userModel.avatar.value);
    return buildAvatarWidget(
      avatar: avatar,
      size: 44,
    );
  }
}

class _Checkbox extends StatefulWidget {
  final String label;
  final bool Function() getValue;
  final Future<void> Function(bool) setValue;

  const _Checkbox(
      {Key? key,
      required this.label,
      required this.getValue,
      required this.setValue})
      : super(key: key);

  @override
  State<_Checkbox> createState() => _CheckboxState();
}

class _CheckboxState extends State<_Checkbox> {
  var value = false;

  @override
  initState() {
    super.initState();
    value = widget.getValue();
  }

  @override
  Widget build(BuildContext context) {
    onChanged(bool b) async {
      await widget.setValue(b);
      setState(() {
        value = widget.getValue();
      });
    }

    return GestureDetector(
      child: Row(
        children: [
          Checkbox(
            value: value,
            onChanged: (_) => onChanged(!value),
          ).marginOnly(right: 5),
          Expanded(
            child: Text(translate(widget.label)),
          )
        ],
      ).marginOnly(left: _kCheckBoxLeftMargin),
      onTap: () => onChanged(!value),
    );
  }
}

class _Printer extends StatefulWidget {
  const _Printer({super.key});

  @override
  State<_Printer> createState() => __PrinterState();
}

class __PrinterState extends State<_Printer> {
  @override
  Widget build(BuildContext context) {
    final scrollController = ScrollController();
    return ListView(controller: scrollController, children: [
      outgoing(context),
      incoming(context),
    ]).marginOnly(
        bottom: CenterTheme.active(context) ? 0 : _kListViewBottomMargin);
  }

  Widget outgoing(BuildContext context) {
    final isSupportPrinterDriver =
        bind.mainGetCommonSync(key: 'is-support-printer-driver') == 'true';

    Widget tipOsNotSupported() {
      return Align(
        alignment: Alignment.topLeft,
        child: Text(translate('printer-os-requirement-tip')),
      ).marginOnly(left: _kCardLeftMargin);
    }

    Widget tipClientNotInstalled() {
      return Align(
        alignment: Alignment.topLeft,
        child:
            Text(translate('printer-requires-installed-{$appName}-client-tip')),
      ).marginOnly(left: _kCardLeftMargin);
    }

    Widget tipPrinterNotInstalled() {
      final failedMsg = ''.obs;
      platformFFI.registerEventHandler(
          'install-printer-res', 'install-printer-res', (evt) async {
        if (evt['success'] as bool) {
          setState(() {});
        } else {
          failedMsg.value = evt['msg'] as String;
        }
      }, replace: true);
      void installPrinter() {
        failedMsg.value = '';
        bind.mainSetCommon(key: 'install-printer', value: '');
      }

      if (CenterTheme.active(context))
        return Obx(() => CenterRow(
            centerLabel('远程打印机', translate('Remote Printer')),
            OutlinedButton(
                onPressed: installPrinter,
                child: Text(centerLabel(
                    '安装打印机', translate('Install {$appName} Printer')))),
            note: failedMsg.value.isEmpty
                ? centerLabel('尚未安装虚拟打印机',
                    translate('printer-{$appName}-not-installed-tip'))
                : failedMsg.value));
      return Column(children: [
        Obx(
          () => failedMsg.value.isNotEmpty
              ? Offstage()
              : Align(
                  alignment: Alignment.topLeft,
                  child: Text(translate('printer-{$appName}-not-installed-tip'))
                      .marginOnly(bottom: 10.0),
                ),
        ),
        Obx(
          () => failedMsg.value.isEmpty
              ? Offstage()
              : Align(
                  alignment: Alignment.topLeft,
                  child: Text(failedMsg.value,
                          style: DefaultTextStyle.of(context)
                              .style
                              .copyWith(color: Colors.red))
                      .marginOnly(bottom: 10.0)),
        ),
        _Button('Install {$appName} Printer', installPrinter)
      ]).marginOnly(left: _kCardLeftMargin, bottom: 2.0);
    }

    Widget tipReady() {
      return Align(
        alignment: Alignment.topLeft,
        child: Text(translate('printer-{$appName}-ready-tip')),
      ).marginOnly(left: _kCardLeftMargin);
    }

    final installed = bind.mainIsInstalled();
    // `is-printer-installed` may fail, but it's rare case.
    // Add additional error message here if it's really needed.
    final isPrinterInstalled =
        bind.mainGetCommonSync(key: 'is-printer-installed') == 'true';

    if (CenterTheme.active(context)) {
      final ready = installed && isPrinterInstalled && isSupportPrinterDriver;
      return CenterGroup(
          centerLabel('发出打印任务', translate('Outgoing Print Jobs')), [
        if (isSupportPrinterDriver && installed && !isPrinterInstalled)
          tipPrinterNotInstalled()
        else
          CenterRow(
              centerLabel('远程打印机', translate('Remote Printer')),
              !installed &&
                      isSupportPrinterDriver &&
                      !bind.isDisableInstallation()
                  ? TextButton.icon(
                      style: TextButton.styleFrom(
                          backgroundColor: context.tone(0xff1b3333, 0xffdcf4ee),
                          foregroundColor: context.selectedInk,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8))),
                      onPressed: () async {
                        await rustDeskWinManager.closeAllSubWindows();
                        bind.mainGotoInstall();
                      },
                      icon: CenterGlyph.install
                          .icon(size: 16, color: context.selectedInk),
                      label: Text(centerLabel('安装到本机', translate('Install'))))
                  : ready
                      ? Text(centerLabel('已就绪', translate('Ready')),
                          style: TextStyle(color: context.selectedInk))
                      : const SizedBox.shrink(),
              note: !isSupportPrinterDriver
                  ? translate('printer-os-requirement-tip')
                  : ready
                      ? centerLabel(
                          '虚拟打印机可用', translate('printer-{$appName}-ready-tip'))
                      : centerLabel(
                          '请先安装客户端',
                          translate(
                              'printer-requires-installed-{$appName}-client-tip')))
      ]);
    }
    final List<Widget> children = [];
    if (!isSupportPrinterDriver) {
      children.add(tipOsNotSupported());
    } else {
      children.addAll([
        if (!installed) tipClientNotInstalled(),
        if (installed && !isPrinterInstalled) tipPrinterNotInstalled(),
        if (installed && isPrinterInstalled) tipReady()
      ]);
    }
    return _Card(title: 'Outgoing Print Jobs', children: children);
  }

  Widget incoming(BuildContext context) {
    onRadioChanged(String value) async {
      await bind.mainSetLocalOption(
          key: kKeyPrinterIncomingJobAction, value: value);
      setState(() {});
    }

    PrinterOptions printerOptions = PrinterOptions.load();
    Future<void> selectPrinter(String value) async {
      await bind.mainSetLocalOption(key: kKeyPrinterSelected, value: value);
      setState(() {});
    }

    if (CenterTheme.active(context))
      return CenterGroup(
          centerLabel('接收打印任务', translate('Incoming Print Jobs')), [
        CenterRow(
            centerLabel('收到打印任务时', 'Incoming job action'),
            CenterSelect({
              kValuePrinterIncomingJobDismiss:
                  centerLabel('忽略', translate('Dismiss')),
              kValuePrinterIncomingJobDefault: centerLabel(
                  '使用默认打印机', translate('use-the-default-printer-tip')),
              kValuePrinterIncomingJobSelected: centerLabel(
                  '指定打印机', translate('use-the-selected-printer-tip'))
            }, printerOptions.action, onRadioChanged)),
        if (printerOptions.action == kValuePrinterIncomingJobSelected &&
            printerOptions.printerNames.isNotEmpty)
          CenterRow(
              centerLabel('打印机', translate('Printer')),
              CenterSelect(
                  {for (final name in printerOptions.printerNames) name: name},
                  printerOptions.printerName,
                  selectPrinter)),
        if (printerOptions.action != kValuePrinterIncomingJobDismiss)
          _OptionCheckBox(context, 'auto-print-tip', kKeyPrinterAllowAutoPrint,
              isServer: false)
      ]);
    return _Card(title: 'Incoming Print Jobs', children: [
      _Radio(context,
          value: kValuePrinterIncomingJobDismiss,
          groupValue: printerOptions.action,
          label: 'Dismiss',
          onChanged: onRadioChanged),
      _Radio(context,
          value: kValuePrinterIncomingJobDefault,
          groupValue: printerOptions.action,
          label: 'use-the-default-printer-tip',
          onChanged: onRadioChanged),
      _Radio(context,
          value: kValuePrinterIncomingJobSelected,
          groupValue: printerOptions.action,
          label: 'use-the-selected-printer-tip',
          onChanged: onRadioChanged),
      if (printerOptions.printerNames.isNotEmpty)
        ComboBox(
          initialKey: printerOptions.printerName,
          keys: printerOptions.printerNames,
          values: printerOptions.printerNames,
          enabled: printerOptions.action == kValuePrinterIncomingJobSelected,
          onChanged: selectPrinter,
        ).marginOnly(left: 10),
      _OptionCheckBox(
        context,
        'auto-print-tip',
        kKeyPrinterAllowAutoPrint,
        isServer: false,
        enabled: printerOptions.action != kValuePrinterIncomingJobDismiss,
      )
    ]);
  }
}

class _About extends StatefulWidget {
  const _About({Key? key}) : super(key: key);

  @override
  State<_About> createState() => _AboutState();
}

class _AboutState extends State<_About> {
  @override
  Widget build(BuildContext context) {
    return futureBuilder(future: () async {
      final license = await bind.mainGetLicense();
      final version = await bind.mainGetVersion();
      final buildDate = await bind.mainGetBuildDate();
      final fingerprint = await bind.mainGetFingerprint();
      final myId = await bind.mainGetMyId();
      return {
        'license': license,
        'version': version,
        'buildDate': buildDate,
        'fingerprint': fingerprint,
        'myId': myId
      };
    }(), hasData: (data) {
      final license = data['license'].toString();
      final version = data['version'].toString();
      final buildDate = data['buildDate'].toString();
      final fingerprint = data['fingerprint'].toString();
      final myId = data['myId'].toString();
      const linkStyle = TextStyle(decoration: TextDecoration.underline);
      if (CenterTheme.active(context)) {
        final dim = TextStyle(color: context.subtle, fontSize: 13);
        return ListView(children: [
          CenterGroup(appName, [
            CenterRow(centerLabel('客户端版本', translate('Version')),
                SelectableText(version, style: dim)),
            CenterRow(
                centerLabel('运行方式', 'Deployment'),
                Text(
                    bind.mainIsInstalled()
                        ? centerLabel('已安装', 'Installed')
                        : centerLabel('免安装', 'Portable'),
                    style: dim)),
            CenterRow(
                centerLabel('开源许可', 'Open source licenses'),
                OutlinedButton(
                    onPressed: () => showLicensePage(
                        context: context,
                        applicationName: appName,
                        applicationVersion: version,
                        applicationLegalese:
                            '© Purslane Technology Pte. Ltd. · RustDesk\n$license'),
                    child: Text(centerLabel('查看', translate('View')))),
                note: centerLabel('基于 RustDesk 开源客户端',
                    'Based on the RustDesk open source client')),
          ]),
          Text('© Purslane Technology Pte. Ltd. · RustDesk', style: dim),
          const SizedBox(height: 10),
          ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(centerLabel('详细信息', 'Details'), style: dim),
              children: [
                Align(
                    alignment: Alignment.centerLeft,
                    child: SelectionArea(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          SelectionArea(
                              child:
                                  Text('${translate('Build Date')}: $buildDate')
                                      .marginSymmetric(vertical: 4.0)),
                          if (!isWeb)
                            SelectionArea(
                                child: Text(
                                        '${translate('Fingerprint')}: $fingerprint')
                                    .marginSymmetric(vertical: 4.0)),
                          SelectionArea(
                              child: Text('${translate('ID')}: $myId')
                                  .marginSymmetric(vertical: 4.0)),
                          InkWell(
                              onTap: () {
                                launchUrlString(
                                    'https://rustdesk.com/privacy.html');
                              },
                              child: Text(
                                translate('Privacy Statement'),
                                style: linkStyle,
                              ).marginSymmetric(vertical: 4.0)),
                          InkWell(
                              onTap: () {
                                launchUrlString('https://rustdesk.com');
                              },
                              child: Text(
                                translate('Website'),
                                style: linkStyle,
                              ).marginSymmetric(vertical: 4.0)),
                          Text(license, style: dim),
                          Text(translate('Slogan_tip'), style: dim)
                        ])))
              ])
        ]);
      }
      final scrollController = ScrollController();
      return SingleChildScrollView(
        controller: scrollController,
        child: _Card(title: translate('About RustDesk'), children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(
                height: 8.0,
              ),
              SelectionArea(
                  child: Text('${translate('Version')}: $version')
                      .marginSymmetric(vertical: 4.0)),
              SelectionArea(
                  child: Text('${translate('Build Date')}: $buildDate')
                      .marginSymmetric(vertical: 4.0)),
              if (!isWeb)
                SelectionArea(
                    child: Text('${translate('Fingerprint')}: $fingerprint')
                        .marginSymmetric(vertical: 4.0)),
              SelectionArea(
                  child: Text('${translate('ID')}: $myId')
                      .marginSymmetric(vertical: 4.0)),
              InkWell(
                  onTap: () {
                    launchUrlString('https://rustdesk.com/privacy.html');
                  },
                  child: Text(
                    translate('Privacy Statement'),
                    style: linkStyle,
                  ).marginSymmetric(vertical: 4.0)),
              InkWell(
                  onTap: () {
                    launchUrlString('https://rustdesk.com');
                  },
                  child: Text(
                    translate('Website'),
                    style: linkStyle,
                  ).marginSymmetric(vertical: 4.0)),
              Container(
                decoration: const BoxDecoration(color: Color(0xFF2c8cff)),
                padding:
                    const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
                child: SelectionArea(
                    child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Copyright © ${DateTime.now().toString().substring(0, 4)} Purslane Tech Pte. Ltd.\n$license',
                            style: const TextStyle(color: Colors.white),
                          ),
                          Text(
                            translate('Slogan_tip'),
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Colors.white),
                          )
                        ],
                      ),
                    ),
                  ],
                )),
              ).marginSymmetric(vertical: 4.0)
            ],
          ).marginOnly(left: _kContentHMargin)
        ]),
      );
    });
  }
}

//#endregion

//#region components

// ignore: non_constant_identifier_names
Widget _Card(
    {required String title,
    required List<Widget> children,
    List<Widget>? title_suffix}) {
  return Builder(builder: (context) {
    if (CenterTheme.active(context)) {
      return CenterGroup(translate(title), children, suffix: title_suffix);
    }
    return Row(
      children: [
        Flexible(
          child: SizedBox(
            width: _kCardFixedWidth,
            child: Card(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text(
                        translate(title),
                        textAlign: TextAlign.start,
                        style: const TextStyle(
                          fontSize: _kTitleFontSize,
                        ),
                      )),
                      ...?title_suffix
                    ],
                  ).marginOnly(left: _kContentHMargin, top: 10, bottom: 10),
                  ...children.map(
                      (e) => e.marginOnly(top: 4, right: _kContentHMargin)),
                ],
              ).marginOnly(bottom: 10),
            ).marginOnly(left: _kCardLeftMargin, top: 15),
          ),
        ),
      ],
    );
  });
}

Widget _settingSwitch(String label, bool value, ValueChanged<bool>? onChanged) {
  const labels = {
    'Enable keyboard/mouse': '键盘与鼠标',
    'Enable clipboard': '剪贴板',
    'Enable file transfer': '文件传输',
    'Enable audio': '音频',
    'Enable remote printer': '远程打印',
    'Enable camera': '摄像头',
    'Enable terminal': '终端',
    'Enable TCP tunneling': 'TCP 隧道',
    'auto_disconnect_option_tip': '空闲时自动断开连接',
    'Deny LAN discovery': '禁止局域网发现',
    'Enable direct IP access': '允许直接通过 IP 访问',
    'allow-only-conn-window-open-tip': '仅在主窗口打开时允许连接',
    'Enable Unicode input': '启用 Unicode 输入',
    'Enable keyboard shortcuts in remote session': '在远程会话中启用快捷键',
    'Reverse mouse wheel': '反转鼠标滚轮',
    'swap-left-right-mouse': '交换鼠标左右键',
    'Follow remote cursor': '跟随远程光标',
    'Follow remote window focus': '跟随远程窗口焦点',
    'Show remote cursor': '显示远程光标',
    'Zoom cursor': '缩放远程光标',
    'Capture screen using DirectX': '使用 DirectX 截取屏幕',
    'Remove wallpaper during incoming sessions': '本机被控制时移除壁纸',
    'Automatically record incoming sessions': '自动录制传入会话',
    'Automatically record outgoing sessions': '自动录制传出会话',
    'auto-print-tip': '允许自动打印',
    'Open connection in new tab': '在新标签页中打开连接',
    'Confirm before closing multiple tabs': '关闭多个标签页前确认',
    'allow-remote-toolbar-docking-any-edge': '允许工具栏停靠到任意边缘',
    'keep-awake-during-outgoing-sessions-label': '控制远程设备时保持唤醒',
    'Check for software update on startup': '启动时检查更新',
    'Enable hardware codec': '硬件编解码',
    'True color (4:4:4)': '真彩色（4:4:4）',
    'Show quality monitor': '显示连接信息',
    'Collapse toolbar': '默认收起工具栏',
    'Show displays as individual windows': '多个显示器分别在独立窗口显示',
    'Mute': '远程会话默认静音',
    'Enable file copy and paste': '启用文件复制粘贴',
    'Sync clipboard between sessions': '在多个会话间同步剪贴板',
    'Enable IPv6 P2P connection': '允许 IPv6 直连',
    'Enable WebRTC P2P connection': '启用 WebRTC 直连',
    'Enable TCP hole punching': '启用 TCP 打洞',
    'Enable UDP hole punching': '启用 UDP 打洞',
  };
  final native = translate(label);
  final note = switch (label) {
    'Show quality monitor' => centerLabel('帧率、延迟、码率等', 'FPS, latency, bitrate'),
    'Automatically record incoming sessions' =>
      centerLabel('其他设备连接本机时', 'When another device connects to this computer'),
    'Automatically record outgoing sessions' =>
      centerLabel('本机连接其他设备时', 'When connecting to another device'),
    _ => null
  };
  return CenterSwitch(
      centerLabel(labels[label] ?? native, native), value, onChanged,
      note: note);
}

// ignore: non_constant_identifier_names
Widget _OptionCheckBox(
  BuildContext context,
  String label,
  String key, {
  Function(bool)? update,
  bool reverse = false,
  bool enabled = true,
  Icon? checkedIcon,
  bool? fakeValue,
  bool isServer = true,
  bool Function()? optGetter,
  Future<void> Function(String, bool)? optSetter,
  // Optional widget rendered between the label and the trailing space.
  Widget? trailing,
}) {
  getOpt() => optGetter != null
      ? optGetter()
      : (isServer
          ? mainGetBoolOptionSync(key)
          : mainGetLocalBoolOptionSync(key));
  bool value = getOpt();
  final isOptFixed = isOptionFixed(key);
  if (reverse) value = !value;
  var ref = value.obs;
  onChanged(option) async {
    if (option != null) {
      if (reverse) option = !option;
      final setter =
          optSetter ?? (isServer ? mainSetBoolOption : mainSetLocalBoolOption);
      await setter(key, option);
      final readOption = getOpt();
      if (reverse) {
        ref.value = !readOption;
      } else {
        ref.value = readOption;
      }
      update?.call(readOption);
    }
  }

  if (fakeValue != null) {
    ref.value = fakeValue;
    enabled = false;
  }

  if (CenterTheme.active(context) &&
      checkedIcon == null &&
      (trailing == null || trailing is InfoTooltipIcon)) {
    final toggle = Obx(() => _settingSwitch(
        label, ref.value, enabled && !isOptFixed ? onChanged : null));
    return trailing is InfoTooltipIcon
        ? Tooltip(message: translate(trailing.tipKey), child: toggle)
        : toggle;
  }
  return GestureDetector(
    child: Obx(
      () => Row(
        children: [
          Checkbox(
                  value: ref.value,
                  onChanged: enabled && !isOptFixed ? onChanged : null)
              .marginOnly(right: 5),
          Offstage(
            offstage: !ref.value || checkedIcon == null,
            child: checkedIcon?.marginOnly(right: 5),
          ),
          // Without `trailing`, keep the original Expanded(Text) layout.
          if (trailing == null)
            Expanded(
                child: Text(
              translate(label),
              style: TextStyle(color: disabledTextColor(context, enabled)),
            ))
          else ...[
            Flexible(
              child: Text(
                translate(label),
                style: TextStyle(color: disabledTextColor(context, enabled)),
              ),
            ),
            trailing,
            const Spacer(),
          ],
        ],
      ),
    ).marginOnly(left: _kCheckBoxLeftMargin),
    onTap: enabled && !isOptFixed
        ? () {
            onChanged(!ref.value);
          }
        : null,
  );
}

// ignore: non_constant_identifier_names
Widget _Radio<T>(BuildContext context,
    {required T value,
    required T groupValue,
    required String label,
    required Function(T value)? onChanged,
    bool autoNewLine = true}) {
  final onChange2 = onChanged != null
      ? (T? value) {
          if (value != null) {
            onChanged(value);
          }
        }
      : null;
  return GestureDetector(
    child: Row(
      children: [
        Radio<T>(value: value, groupValue: groupValue, onChanged: onChange2),
        Expanded(
          child: Text(translate(label),
                  overflow: autoNewLine ? null : TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: _kContentFontSize,
                      color: disabledTextColor(context, onChange2 != null)))
              .marginOnly(left: 5),
        ),
      ],
    ).marginOnly(left: _kRadioLeftMargin),
    onTap: () => onChange2?.call(value),
  );
}

class WaylandCard extends StatefulWidget {
  const WaylandCard({Key? key}) : super(key: key);

  @override
  State<WaylandCard> createState() => _WaylandCardState();
}

class _WaylandCardState extends State<WaylandCard> {
  final restoreTokenKey = 'wayland-restore-token';
  static const _kClearShortcutsInhibitorEventKey =
      'clear-gnome-shortcuts-inhibitor-permission-res';
  final _clearShortcutsInhibitorFailedMsg = ''.obs;
  // Don't show the shortcuts permission reset button for now.
  // Users can change it manually:
  //   "Settings" -> "Apps" -> "RustDesk" -> "Permissions" -> "Inhibit Shortcuts".
  // For resetting(clearing) the permission from the portal permission store, you can
  // use (replace <desktop-id> with the RustDesk desktop file ID):
  //   busctl --user call org.freedesktop.impl.portal.PermissionStore \
  //   /org/freedesktop/impl/portal/PermissionStore org.freedesktop.impl.portal.PermissionStore \
  //   DeletePermission sss "gnome" "shortcuts-inhibitor" "<desktop-id>"
  // On a native install this is typically "rustdesk.desktop"; on Flatpak it is usually
  // the exported desktop ID derived from the Flatpak app-id (e.g. "com.rustdesk.RustDesk.desktop").
  //
  // We may add it back in the future if needed.
  final showResetInhibitorPermission = false;

  @override
  void initState() {
    super.initState();
    if (showResetInhibitorPermission) {
      platformFFI.registerEventHandler(
          _kClearShortcutsInhibitorEventKey, _kClearShortcutsInhibitorEventKey,
          (evt) async {
        if (!mounted) return;
        if (evt['success'] == true) {
          setState(() {});
        } else {
          _clearShortcutsInhibitorFailedMsg.value =
              evt['msg'] as String? ?? 'Unknown error';
        }
      });
    }
  }

  @override
  void dispose() {
    if (showResetInhibitorPermission) {
      platformFFI.unregisterEventHandler(
          _kClearShortcutsInhibitorEventKey, _kClearShortcutsInhibitorEventKey);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return futureBuilder(
      future: bind.mainHandleWaylandScreencastRestoreToken(
          key: restoreTokenKey, value: "get"),
      hasData: (restoreToken) {
        final hasShortcutsPermission = showResetInhibitorPermission &&
            bind.mainGetCommonSync(
                    key: "has-gnome-shortcuts-inhibitor-permission") ==
                "true";

        final children = [
          if (isLinux &&
              bind.mainIsInstalled() &&
              !bind.isOutgoingOnly() &&
              !bind.isDisableSettings() &&
              bind.mainGetCommonSync(key: 'is-drm-capture-supported') ==
                  'true') ...[
            _OptionCheckBox(
                context, 'Use DRM screen capture', kOptionAllowDrmCapture),
            Align(
              alignment: Alignment.topLeft,
              child: Text(translate('drm-capture-tip')),
            ).marginOnly(left: _kCardLeftMargin),
          ],
          if (restoreToken.isNotEmpty)
            _buildClearScreenSelection(context, restoreToken),
          if (hasShortcutsPermission)
            _buildClearShortcutsInhibitorPermission(context),
        ];
        return Offstage(
          offstage: children.isEmpty,
          child: _Card(title: 'Wayland', children: children),
        );
      },
    );
  }

  Widget _buildClearScreenSelection(BuildContext context, String restoreToken) {
    onConfirm() async {
      final msg = await bind.mainHandleWaylandScreencastRestoreToken(
          key: restoreTokenKey, value: "clear");
      gFFI.dialogManager.dismissAll();
      if (msg.isNotEmpty) {
        msgBox(gFFI.sessionId, 'custom-nocancel', 'Error', msg, '',
            gFFI.dialogManager);
      } else {
        setState(() {});
      }
    }

    showConfirmMsgBox() => msgBoxCommon(
            gFFI.dialogManager,
            'Confirmation',
            Text(
              translate('confirm_clear_Wayland_screen_selection_tip'),
            ),
            [
              dialogButton('OK', onPressed: onConfirm),
              dialogButton('Cancel',
                  onPressed: () => gFFI.dialogManager.dismissAll())
            ]);

    return _Button(
      'Clear Wayland screen selection',
      showConfirmMsgBox,
      tip: 'clear_Wayland_screen_selection_tip',
      style: ButtonStyle(
        backgroundColor: MaterialStateProperty.all<Color>(
            Theme.of(context).colorScheme.error.withOpacity(0.75)),
      ),
    );
  }

  Widget _buildClearShortcutsInhibitorPermission(BuildContext context) {
    onConfirm() {
      _clearShortcutsInhibitorFailedMsg.value = '';
      bind.mainSetCommon(
          key: "clear-gnome-shortcuts-inhibitor-permission", value: "");
      gFFI.dialogManager.dismissAll();
    }

    showConfirmMsgBox() => msgBoxCommon(
            gFFI.dialogManager,
            'Confirmation',
            Text(
              translate('confirm-clear-shortcuts-inhibitor-permission-tip'),
            ),
            [
              dialogButton('OK', onPressed: onConfirm),
              dialogButton('Cancel',
                  onPressed: () => gFFI.dialogManager.dismissAll())
            ]);

    return Column(children: [
      Obx(
        () => _clearShortcutsInhibitorFailedMsg.value.isEmpty
            ? Offstage()
            : Align(
                alignment: Alignment.topLeft,
                child: Text(_clearShortcutsInhibitorFailedMsg.value,
                        style: DefaultTextStyle.of(context)
                            .style
                            .copyWith(color: Colors.red))
                    .marginOnly(bottom: 10.0)),
      ),
      _Button(
        'Reset keyboard shortcuts permission',
        showConfirmMsgBox,
        tip: 'clear-shortcuts-inhibitor-permission-tip',
        style: ButtonStyle(
          backgroundColor: MaterialStateProperty.all<Color>(
              Theme.of(context).colorScheme.error.withOpacity(0.75)),
        ),
      ),
    ]);
  }
}

// ignore: non_constant_identifier_names
Widget _Button(String label, Function() onPressed,
    {bool enabled = true, String? tip, ButtonStyle? style}) {
  var button = ElevatedButton(
    onPressed: enabled ? onPressed : null,
    child: Text(
      translate(label),
    ).marginSymmetric(horizontal: 15),
    style: style,
  );
  StatefulWidget child;
  if (tip == null) {
    child = button;
  } else {
    child = Tooltip(message: translate(tip), child: button);
  }
  return Row(children: [
    child,
  ]).marginOnly(left: _kContentHMargin);
}

// ignore: non_constant_identifier_names
Widget _SubButton(String label, Function() onPressed, [bool enabled = true]) {
  return Row(
    children: [
      ElevatedButton(
        onPressed: enabled ? onPressed : null,
        child: Text(
          translate(label),
        ).marginSymmetric(horizontal: 15),
      ),
    ],
  ).marginOnly(left: _kContentHSubMargin);
}

// ignore: non_constant_identifier_names
Widget _SubLabeledWidget(BuildContext context, String label, Widget child,
    {bool enabled = true}) {
  if (CenterTheme.active(context) &&
      (label == 'Port' || label == 'Timeout in minutes')) {
    return CenterRow(
        label == 'Port'
            ? translate(label)
            : centerLabel('超时时间（分钟）', translate(label)),
        child);
  }
  return Row(
    children: [
      Text(
        '${translate(label)}: ',
        style: TextStyle(color: disabledTextColor(context, enabled)),
      ),
      SizedBox(
        width: 10,
      ),
      child,
    ],
  ).marginOnly(left: _kContentHSubMargin);
}

Widget _lock(
  bool locked,
  String label,
  Function() onUnlock,
) {
  Future<void> unlock() async {
    final unlockPin = bind.mainGetUnlockPin();
    if (unlockPin.isEmpty || isUnlockPinDisabled()) {
      bool checked = await callMainCheckSuperUserPermission();
      if (checked) {
        onUnlock();
      }
    } else {
      checkUnlockPinDialog(unlockPin, onUnlock);
    }
  }

  return Builder(builder: (context) {
    if (CenterTheme.active(context)) {
      if (!locked) return const SizedBox.shrink();
      final text = centerLabel(
          label == 'Unlock Security Settings' ? '更改安全设置前需解锁' : '更改网络设置前需解锁',
          translate(label));
      return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: context.tone(0xff38434e, 0xffd7e1e9)),
              color: context.tone(0xff1d2731, 0xfff2f6f8)),
          child: Row(children: [
            Icon(Icons.lock_outline_rounded, size: 18, color: context.subtle),
            const SizedBox(width: 10),
            Expanded(
                child: Text(text,
                    style: TextStyle(
                        fontSize: 13,
                        color: context.tone(0xffb6c7d4, 0xff344b5a)))),
            TextButton(
                style: TextButton.styleFrom(
                    backgroundColor: context.tone(0xff22413e, 0xffdcf4ee),
                    foregroundColor: context.selectedInk,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8))),
                onPressed: unlock,
                child: Text(centerLabel('解锁', translate('Unlock'))))
          ]));
    }
    return Offstage(
        offstage: !locked,
        child: Row(
          children: [
            Flexible(
              child: SizedBox(
                width: _kCardFixedWidth,
                child: Card(
                  child: ElevatedButton(
                    child: SizedBox(
                        height: 25,
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.security_sharp,
                                size: 20,
                              ),
                              Text(translate(label)).marginOnly(left: 5),
                            ]).marginSymmetric(vertical: 2)),
                    onPressed: unlock,
                  ).marginSymmetric(horizontal: 2, vertical: 4),
                ).marginOnly(left: _kCardLeftMargin),
              ).marginOnly(top: 10),
            ),
          ],
        ));
  });
}

_LabeledTextField(
    BuildContext context,
    String label,
    TextEditingController controller,
    String errorText,
    bool enabled,
    bool secure) {
  return Table(
    columnWidths: const {
      0: FixedColumnWidth(150),
      1: FlexColumnWidth(),
    },
    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
    children: [
      TableRow(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Text(
              '${translate(label)}:',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 16,
                color: disabledTextColor(context, enabled),
              ),
            ),
          ),
          TextField(
            controller: controller,
            enabled: enabled,
            obscureText: secure,
            autocorrect: false,
            decoration: InputDecoration(
              errorText: errorText.isNotEmpty ? errorText : null,
            ),
            style: TextStyle(
              color: disabledTextColor(context, enabled),
            ),
          ).workaroundFreezeLinuxMint(),
        ],
      ),
    ],
  ).marginOnly(bottom: 8);
}

class _CountDownButton extends StatefulWidget {
  _CountDownButton({
    Key? key,
    required this.text,
    required this.second,
    required this.onPressed,
  }) : super(key: key);
  final String text;
  final VoidCallback? onPressed;
  final int second;

  @override
  State<_CountDownButton> createState() => _CountDownButtonState();
}

class _CountDownButtonState extends State<_CountDownButton> {
  bool _isButtonDisabled = false;

  late int _countdownSeconds = widget.second;

  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCountdownTimer() {
    _timer = Timer.periodic(Duration(seconds: 1), (timer) {
      if (_countdownSeconds <= 0) {
        setState(() {
          _isButtonDisabled = false;
        });
        timer.cancel();
      } else {
        setState(() {
          _countdownSeconds--;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: _isButtonDisabled
          ? null
          : () {
              widget.onPressed?.call();
              setState(() {
                _isButtonDisabled = true;
                _countdownSeconds = widget.second;
              });
              _startCountdownTimer();
            },
      child: Text(
        _isButtonDisabled ? '$_countdownSeconds s' : translate(widget.text),
      ),
    );
  }
}

// Tappable row that pushes the shortcut configuration page.
class _ShortcutsConfigureRow extends StatelessWidget {
  // ignore: unused_element
  const _ShortcutsConfigureRow({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    void configure() {
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => const DesktopKeyboardShortcutsPage(),
      ));
    }

    if (CenterTheme.active(context))
      return CenterRow(
          centerLabel('键盘快捷键', translate('Keyboard shortcuts')),
          OutlinedButton(
              onPressed: configure,
              child: Text(centerLabel('管理', translate('Configure')))));
    return InkWell(
      onTap: configure,
      child: Row(
        children: [
          Expanded(
            child: Text(translate('Configure shortcuts...')),
          ),
          Icon(Icons.arrow_forward_ios,
                  size: 16, color: disabledTextColor(context, true))
              .marginOnly(right: 4),
        ],
      ).marginOnly(
        left: _kCheckBoxLeftMargin,
        top: 6,
        bottom: 6,
      ),
    );
  }
}

//#endregion

//#region dialogs

void changeSocks5Proxy() async {
  var socks = await bind.mainGetSocks();

  String proxy = '';
  String proxyMsg = '';
  String username = '';
  String password = '';
  if (socks.length == 3) {
    proxy = socks[0];
    username = socks[1];
    password = socks[2];
  }
  var proxyController = TextEditingController(text: proxy);
  var userController = TextEditingController(text: username);
  var pwdController = TextEditingController(text: password);
  RxBool obscure = true.obs;

  // proxy settings
  // The following option is a not real key, it is just used for custom client advanced settings.
  const String optionProxyUrl = "proxy-url";
  final isOptFixed = isOptionFixed(optionProxyUrl);

  var isInProgress = false;
  gFFI.dialogManager.show((setState, close, context) {
    submit() async {
      setState(() {
        proxyMsg = '';
        isInProgress = true;
      });
      cancel() {
        setState(() {
          isInProgress = false;
        });
      }

      proxy = proxyController.text.trim();
      username = userController.text.trim();
      password = pwdController.text.trim();

      proxyMsg = await saveProxyConfig(proxy, username, password);
      if (proxyMsg.isNotEmpty) {
        cancel();
        return;
      }
      close();
    }

    return CustomAlertDialog(
      title: Text(translate('Socks5/Http(s) Proxy')),
      content: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 500),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (!isMobile)
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 140),
                    child: Align(
                        alignment: Alignment.centerRight,
                        child: Row(
                          children: [
                            Text(
                              translate('Server'),
                            ).marginOnly(right: 4),
                            Tooltip(
                              waitDuration: Duration(milliseconds: 0),
                              message: translate("default_proxy_tip"),
                              child: Icon(
                                Icons.help_outline_outlined,
                                size: 16,
                                color: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.color
                                    ?.withOpacity(0.5),
                              ),
                            ),
                          ],
                        )).marginOnly(right: 10),
                  ),
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      errorText: proxyMsg.isNotEmpty ? proxyMsg : null,
                      labelText: isMobile ? translate('Server') : null,
                      helperText:
                          isMobile ? translate("default_proxy_tip") : null,
                      helperMaxLines: isMobile ? 3 : null,
                    ),
                    controller: proxyController,
                    autofocus: true,
                    enabled: !isOptFixed,
                  ).workaroundFreezeLinuxMint(),
                ),
              ],
            ).marginOnly(bottom: 8),
            Row(
              children: [
                if (!isMobile)
                  ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 140),
                      child: Text(
                        '${translate("Username")}:',
                        textAlign: TextAlign.right,
                      ).marginOnly(right: 10)),
                Expanded(
                  child: TextField(
                    controller: userController,
                    decoration: InputDecoration(
                      labelText: isMobile ? translate('Username') : null,
                    ),
                    enabled: !isOptFixed,
                  ).workaroundFreezeLinuxMint(),
                ),
              ],
            ).marginOnly(bottom: 8),
            Row(
              children: [
                if (!isMobile)
                  ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 140),
                      child: Text(
                        '${translate("Password")}:',
                        textAlign: TextAlign.right,
                      ).marginOnly(right: 10)),
                Expanded(
                  child: Obx(() => TextField(
                        obscureText: obscure.value,
                        decoration: InputDecoration(
                            labelText: isMobile ? translate('Password') : null,
                            suffixIcon: IconButton(
                                onPressed: () => obscure.value = !obscure.value,
                                icon: Icon(obscure.value
                                    ? Icons.visibility_off
                                    : Icons.visibility))),
                        controller: pwdController,
                        enabled: !isOptFixed,
                        maxLength: bind.mainMaxEncryptLen(),
                      ).workaroundFreezeLinuxMint()),
                ),
              ],
            ),
            // NOT use Offstage to wrap LinearProgressIndicator
            if (isInProgress)
              const LinearProgressIndicator().marginOnly(top: 8),
          ],
        ),
      ),
      actions: [
        dialogButton('Cancel', onPressed: close, isOutline: true),
        if (!isOptFixed) dialogButton('OK', onPressed: submit),
      ],
      onSubmit: submit,
      onCancel: close,
    );
  });
}

//#endregion

class _McpConnectionInfo extends StatelessWidget {
  const _McpConnectionInfo();

  @override
  Widget build(BuildContext context) {
    final m = McpServerManager.instance;
    final theme = Theme.of(context);
    final hasError = m.lastError != null;
    final statusColor = hasError
        ? Colors.red
        : (m.running ? Colors.green : theme.disabledColor);
    final status = hasError
        ? m.lastError!
        : (m.running ? translate('Running') : translate('Starting...'));
    final config = const JsonEncoder.withIndent('  ').convert(m.clientConfig());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration:
                  BoxDecoration(color: statusColor, shape: BoxShape.circle),
            ).marginOnly(right: 8),
            Flexible(
              child: Text(status,
                  style: TextStyle(fontSize: 13, color: statusColor),
                  overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 10, bottom: 12),
          padding: const EdgeInsets.only(left: 12, top: 9, bottom: 9),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border.all(color: theme.dividerColor),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SelectableText(
                  config,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_rounded, size: 16),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: config));
                  showToast(translate('Copied'));
                },
              ),
            ],
          ),
        ),
      ],
    ).marginOnly(left: 35, right: 10, top: 4, bottom: 8);
  }
}
