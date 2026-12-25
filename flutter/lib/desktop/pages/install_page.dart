import 'dart:convert';

import '../widgets/device_center.dart';
import '../widgets/center_label.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/widgets/install_directory_confirmation.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' show join;
import 'package:url_launcher/url_launcher_string.dart';
import 'package:window_manager/window_manager.dart';

class InstallPage extends StatefulWidget {
  const InstallPage({Key? key}) : super(key: key);

  @override
  State<InstallPage> createState() => _InstallPageState();
}

class _InstallPageState extends State<InstallPage> {
  final tabController = DesktopTabController(tabType: DesktopTabType.main);

  _InstallPageState() {
    Get.put<DesktopTabController>(tabController);
    const label = "install";
    tabController.add(TabInfo(
        key: label,
        label: label,
        closable: false,
        page: _InstallPageBody(
          key: const ValueKey(label),
        )));
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<DesktopTabController>();
  }

  @override
  Widget build(BuildContext context) {
    return DragToResizeArea(
      resizeEdgeSize: stateGlobal.resizeEdgeSize.value,
      enableResizeEdges: windowManagerEnableResizeEdges,
      child: CenterTheme(
          child: Scaffold(
        body: Builder(
            builder: (context) => PageView(
                  controller: tabController.state.value.pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  children: tabController.state.value.tabs
                      .map((t) => t.page)
                      .toList(),
                )),
      )),
    );
  }
}

class _InstallPageBody extends StatefulWidget {
  const _InstallPageBody({Key? key}) : super(key: key);

  @override
  State<_InstallPageBody> createState() => _InstallPageBodyState();
}

class _InstallPageBodyState extends State<_InstallPageBody>
    with WindowListener {
  static const _printerStatusTimeout = Duration(seconds: 5);

  late final TextEditingController controller;
  final RxBool startmenu = true.obs;
  final RxBool desktopicon = true.obs;
  final RxBool printer = false.obs;
  final RxBool showProgress = false.obs;
  final RxBool btnEnabled = true.obs;
  final RxBool cancelEnabled = true.obs;

  _InstallPageBodyState() {
    controller = TextEditingController(text: bind.installInstallPath());
    final installOptions = jsonDecode(bind.installInstallOptions());
    startmenu.value = installOptions['STARTMENUSHORTCUTS'] != '0';
    desktopicon.value = installOptions['DESKTOPSHORTCUTS'] != '0';
    printer.value = installOptions['PRINTER'] == '1';
  }

  Future<void> _loadPrinterStatus() async {
    btnEnabled.value = false;
    showProgress.value = true;
    try {
      final status = await bind
          .mainGetCommon(key: 'is-printer-installed')
          .timeout(_printerStatusTimeout);
      printer.value = status == 'true';
      if (status != 'true' && status != 'false') {
        debugPrint('Failed to check printer installation status: $status');
      }
    } catch (e) {
      printer.value = false;
      debugPrint('Failed to check printer installation status: $e');
    } finally {
      showProgress.value = false;
      btnEnabled.value = true;
    }
  }

  @override
  void initState() {
    windowManager.addListener(this);
    super.initState();
    if (printer.value) {
      _loadPrinterStatus();
    }
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    controller.dispose();
    super.dispose();
  }

  @override
  void onWindowClose() {
    gFFI.close();
    super.onWindowClose();
    windowManager.setPreventClose(false);
    windowManager.close();
  }

  Widget _option(RxBool option, String label) {
    return Obx(() {
      final enabled = btnEnabled.value;
      return InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: enabled ? () => option.toggle() : null,
          child: Row(children: [
            SizedBox(
                width: 18,
                height: 26,
                child: Checkbox(
                    value: option.value,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4)),
                    activeColor: context.tone(0xff61e4c0, 0xff118670),
                    checkColor: context.night ? CenterTheme.ink : Colors.white,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: enabled ? (v) => option.value = v! : null)),
            const SizedBox(width: 8),
            Expanded(
                child: Text(label,
                    style: TextStyle(
                        fontSize: 14, color: enabled ? null : context.subtle))),
          ]));
    });
  }

  Widget _actions(BuildContext context) {
    // Opening the installer from the client exits the original process.
    // Keep its portable launch action on the secondary button.
    final returnToClient = !bind.installShowRunWithoutInstall();
    return Align(
        alignment: Alignment.centerRight,
        child: Obx(() => Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton(
                      style: TextButton.styleFrom(
                          foregroundColor: context.subtle,
                          minimumSize: const Size(0, 40)),
                      onPressed: cancelEnabled.value &&
                              (!returnToClient || btnEnabled.value)
                          ? () {
                              if (returnToClient) {
                                bind.installRunWithoutInstall();
                              } else {
                                windowManager.close();
                              }
                            }
                          : null,
                      child: Text(centerLabel(
                          '暂不安装',
                          returnToClient
                              ? translate('Run without install')
                              : translate('Cancel')))),
                  ElevatedButton(
                      onPressed: btnEnabled.value ? install : null,
                      child: Text(centerLabel(
                          '同意并安装', translate('Accept and Install')))),
                ])));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => windowManager.startDragging(),
      child: Center(
          child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
            width: 445,
            padding: const EdgeInsets.symmetric(horizontal: 27, vertical: 26),
            decoration: panelDecoration(context,
                radius: 18,
                fill: context.tone(0xff1a242e, 0xffffffff),
                border: context.tone(0xff394855, 0xffdbe4e9)),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: context.tone(0xff20433e, 0xffdcf4ee)),
                        child:
                            CenterGlyph.install.icon(size: 23, color: accent)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(
                            centerLabel('安装到本机', translate('Installation')),
                            style: const TextStyle(
                                fontSize: 19,
                                height: 1.3,
                                fontWeight: FontWeight.w600))),
                    Obx(() => CenterAction(
                        Icons.close,
                        translate('Close'),
                        cancelEnabled.value
                            ? () => windowManager.close()
                            : null)),
                  ]),
                  const SizedBox(height: 18),
                  Text(centerLabel('安装位置', translate('Installation Path')),
                      style: TextStyle(
                          color: context.tone(0xffa4b6c6, 0xff576f81),
                          fontSize: 13)),
                  const SizedBox(height: 9),
                  Row(children: [
                    Expanded(
                        child: Container(
                            key: const ValueKey('installationPath'),
                            height: 39,
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: context.tone(0xff111a23, 0xfff2f6f8),
                              border: Border.all(
                                  color: context.tone(0xff364653, 0xffd7e1e9)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: TextField(
                                controller: controller,
                                readOnly: true,
                                style:
                                    const TextStyle(fontSize: 13, height: 1.4),
                                decoration: null))),
                    const SizedBox(width: 8),
                    Obx(() => SizedBox(
                        height: 39,
                        child: OutlinedButton(
                            onPressed:
                                btnEnabled.value ? selectInstallPath : null,
                            child: Text(
                                centerLabel('更改', translate('Change Path')))))),
                  ]),
                  ValueListenableBuilder<TextEditingValue>(
                      valueListenable: controller,
                      builder: (_, value, __) =>
                          InstallDirectoryWarning(directoryPath: value.text)),
                  const SizedBox(height: 16),
                  _option(
                      desktopicon,
                      centerLabel(
                          '创建桌面快捷方式', translate('Create desktop icon'))),
                  const SizedBox(height: 9),
                  _option(
                      startmenu,
                      centerLabel('创建开始菜单快捷方式',
                          translate('Create start menu shortcuts'))),
                  const SizedBox(height: 9),
                  _option(
                      printer,
                      centerLabel(
                          '安装远程打印机', translate('Install {$appName} Printer'))),
                  const SizedBox(height: 18),
                  Wrap(spacing: 4, runSpacing: 4, children: [
                    Text(
                        centerLabel(
                            '点击“同意并安装”即表示接受', translate('agreement_tip')),
                        style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant)),
                    InkWell(
                        onTap: () => launchUrlString(
                            'https://rustdesk.com/privacy.html'),
                        child: Text(
                            centerLabel('最终用户许可协议',
                                translate('End-user license agreement')),
                            style: TextStyle(fontSize: 12, color: accent))),
                  ]),
                  const SizedBox(height: 18),
                  Obx(() => showProgress.value
                      ? const LinearProgressIndicator()
                      : const Divider()),
                  const SizedBox(height: 18),
                  _actions(context),
                ])),
      )),
    );
  }

  Future<void> install() async {
    if (!btnEnabled.value) return;
    final installPath = controller.text;
    do_install() {
      btnEnabled.value = false;
      cancelEnabled.value = false;
      showProgress.value = true;
      String args = '';
      if (startmenu.value) args += ' startmenu';
      if (desktopicon.value) args += ' desktopicon';
      if (printer.value) args += ' printer';
      bind.installInstallMe(options: args, path: installPath);
    }

    btnEnabled.value = false;
    try {
      final confirmed =
          await confirmInstallDirectory(this.context, targetPath: installPath);
      if (!mounted || !confirmed) return;
      do_install();
    } finally {
      if (mounted && !showProgress.value) btnEnabled.value = true;
    }
  }

  void selectInstallPath() async {
    String? install_path = await FilePicker.platform
        .getDirectoryPath(initialDirectory: controller.text);
    if (install_path != null) {
      controller.text = join(install_path, await bind.mainGetAppName());
    }
  }
}
