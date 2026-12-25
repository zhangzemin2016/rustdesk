import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/shared_state.dart';
import 'package:flutter_hbb/desktop/widgets/remote_toolbar.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_test/flutter_test.dart' hide isWindows;
import 'package:provider/provider.dart';

class _Binding extends Fake implements RustdeskImpl {
  String edge = '';
  final toggles = <String>{};
  String style = 'adaptive';
  Completer<void>? pendingStyle;
  String quality = 'balanced';
  String percent = '100';
  @override
  dynamic noSuchMethod(Invocation invocation) {
    switch (invocation.memberName) {
      case #sessionGetEdgeScrollEdgeThickness:
        return Future<int?>.value(50);
      case #peerGetSessionsCount:
        return 1;
      case #versionToNumber:
        return 0;
      case #mainGetMainDisplay:
        return '{"w":1920,"h":1080}';
      case #mainGetDisplays:
      case #mainSupportedInputSource:
        return '[]';
      case #sessionAlternativeCodecs:
        return Future<String>.value('{}');
      case #sessionGetImageQuality:
        return Future<String>.value(quality);
      case #sessionSetImageQuality:
        quality = invocation.namedArguments[#value];
        return Future<void>.value();
      case #sessionGetViewStyle:
        return Future<String>.value(style);
      case #sessionSetViewStyle:
        return (pendingStyle?.future ?? Future<void>.value()).then((_) {
          style = invocation.namedArguments[#value];
        });
      case #sessionGetFlutterOption:
        return Future<String?>.value(percent);
      case #sessionSetFlutterOption:
        percent = invocation.namedArguments[#v];
        return Future<void>.value();
      case #sessionSendMouse:
        return Future<void>.value();
      case #sessionGetScrollStyle:
      case #sessionGetKeyboardMode:
        return Future<String>.value('');
      case #mainHasFileClipboard:
        return true;
      case #mainCurrentIsWayland:
      case #sessionIsMultiUiSession:
        return false;
      case #sessionGetToggleOptionSync:
        return toggles.contains(invocation.namedArguments[#arg]);
      case #sessionToggleOption:
        final String option = invocation.namedArguments[#value];
        if (!toggles.add(option)) toggles.remove(option);
        return Future<void>.value();
      case #sessionGetReverseMouseWheelSync:
      case #sessionGetCommonSync:
      case #sessionGetAuditServerSync:
      case #mainGetLocalOption:
      case #mainGetBuildinOption:
      case #getLocalFlutterOption:
      case #mainGetUserDefaultOption:
        return '';
      case #mainIsOptionFixed:
      case #isDisableAb:
      case #isIncomingOnly:
      case #isDisableGroupPanel:
      case #isDisableAccount:
        return false;
      case #translate:
        final name = invocation.namedArguments[#name];
        return name == 'Settings' ? '设置' : name;
      case #sessionGetOption:
        return Future<String?>.value('');
      case #sessionGetToggleOption:
        return Future<bool?>.value(
            toggles.contains(invocation.namedArguments[#arg]));
      case #sessionPeerOption:
        if (invocation.namedArguments[#name] == 'remote-menubar-edge') {
          edge = invocation.namedArguments[#value];
        }
        return Future<void>.value();
      case #mainSetLocalOption:
        return Future<void>.value();
      default:
        return super.noSuchMethod(invocation);
    }
  }
}

void main() {
  final binding = _Binding();
  setUpAll(() async {
    if (!isWindows) return;
    isTest = true;
    platformFFI.setBindingForTesting(binding);
    await initGlobalFFI();
    initSharedStates('demo');
    RemoteCountState.init();
    RemoteCountState.find().value = 2;
  });

  Future<void> showToolbar(WidgetTester tester) async {
    binding.style = 'adaptive';
    binding.pendingStyle = null;
    binding.quality = 'balanced';
    binding.percent = '100';
    binding.toggles.clear();
    final state = ToolbarState();
    gFFI.ffiModel.pi.platform = 'Windows';
    gFFI.ffiModel.pi.platformAdditions['has_file_clipboard'] = true;
    gFFI.ffiModel.pi.isSet.value = true;
    await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MyTheme.lightTheme,
        home: Scaffold(
            backgroundColor: const Color(0xff126ba8),
            body: MultiProvider(
                providers: [
                  ChangeNotifierProvider<FfiModel>.value(value: gFFI.ffiModel),
                  ChangeNotifierProvider<RecordingModel>.value(
                      value: gFFI.recordingModel),
                ],
                child: RemoteToolbar(
                    id: 'demo',
                    ffi: gFFI,
                    state: state,
                    onEnterOrLeaveImageSetter: (_, __) {},
                    onEnterOrLeaveImageCleaner: (_) {},
                    setRemoteState: (f) => f())))));
    await tester.pumpAndSettle();
    expect(find.text('控制'), findsOneWidget);
    expect(find.text('断开'), findsOneWidget);
  }

  testWidgets('text toolbar folds automatically without pin or hide buttons',
      (tester) async {
    if (!isWindows) return;
    await showToolbar(tester);
    expect(find.text('固定'), findsNothing);
    expect(find.text('取消固定'), findsNothing);
    expect(find.text('收起'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('断开'), findsNothing);
  });

  Future<void> click(WidgetTester tester, String label) async {
    await tester.tap(find.text(label), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  for (final (label, option) in [
    ('Mute', 'disable-audio'),
    ('Zoom cursor', 'zoom-cursor'),
    ('Enable file copy and paste', 'enable-file-copy-paste'),
    ('Disable clipboard', 'disable-clipboard'),
    ('Lock after session end', 'lock-after-session-end'),
    ('Show remote cursor', 'show-remote-cursor'),
    ('Show quality monitor', 'show-quality-monitor'),
  ]) {
    testWidgets('Display applies $label and reads its state on reopen',
        (tester) async {
      if (!isWindows) return;
      await showToolbar(tester);
      for (final enabled in [true, false]) {
        await click(tester, '画面');
        await click(tester, label);
        expect(find.text(label), findsNothing);
        expect(binding.toggles.contains(option), enabled);
        if (label == 'Show quality monitor') {
          expect(gFFI.qualityMonitorModel.show, enabled);
        }
        await click(tester, '画面');
        expect(
            tester
                .widget<CheckboxMenuButton>(
                    find.widgetWithText(CheckboxMenuButton, label))
                .value,
            enabled);
        await tester.tapAt(const Offset(10, 560));
        await tester.pumpAndSettle();
      }
    });
  }

  testWidgets('Display updates scale and refreshes the active radio option',
      (tester) async {
    if (!isWindows) return;
    await showToolbar(tester);
    await click(tester, '画面');
    await click(tester, 'Scale original');
    expect(binding.style, 'original');
    expect(gFFI.canvasModel.viewStyle.style, 'original');
    final originalScale = gFFI.canvasModel.scale;

    await click(tester, '画面');
    expect(
        tester
            .widget<RadioMenuButton<String>>(
                find.widgetWithText(RadioMenuButton<String>, 'Scale original'))
            .groupValue,
        'original');
    expect(find.text('Zoom cursor'), findsNothing);
    await click(tester, 'Scale adaptive');
    expect(gFFI.canvasModel.viewStyle.style, 'adaptive');
    expect(gFFI.canvasModel.scale, isNot(originalScale));
  });

  testWidgets(
      'Custom scaling waits for the session before revealing its controls',
      (tester) async {
    if (!isWindows) return;
    await showToolbar(tester);
    await click(tester, '画面');
    final pending = binding.pendingStyle = Completer<void>();
    await click(tester, 'Scale custom');
    pending.complete();
    await tester.pumpAndSettle();
    expect(gFFI.canvasModel.viewStyle.style, 'custom');
    expect(find.byTooltip('Increase'), findsOneWidget);
    final before = gFFI.canvasModel.scale;
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(gFFI.canvasModel.scale, closeTo(before * 1.01, 0.001));
  });

  for (final width in [800.0, 1280.0]) {
    testWidgets('Image quality submenu reads the applied quality at $width',
        (tester) async {
      if (!isWindows) return;
      await tester.binding.setSurfaceSize(Size(width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await showToolbar(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(5, 5));
      addTearDown(mouse.removePointer);
      Future<void> pointTo(String label, {bool press = false}) async {
        final pos = tester.getCenter(find.text(label));
        await mouse.moveTo(pos);
        await tester.pumpAndSettle();
        if (press) {
          await mouse.down(pos);
          await mouse.up();
          await tester.pumpAndSettle();
        }
      }

      await pointTo('画面', press: true);
      await pointTo('Image Quality');
      expect(find.text('Good image quality'), findsOneWidget);
      final header = tester.getRect(find.byType(SubmenuButton).first);
      final first = tester
          .getRect(find.widgetWithText(MenuItemButton, 'Good image quality'));
      expect(first.contains(header.center), isFalse);
      await pointTo('Image Quality', press: true);
      expect(find.text('Good image quality'), findsOneWidget);
      await pointTo('Good image quality', press: true);
      expect(binding.quality, 'best');
      await pointTo('画面', press: true);
      await pointTo('Image Quality');
      expect(
          tester
              .widget<RadioMenuButton<String>>(find.widgetWithText(
                  RadioMenuButton<String>, 'Good image quality'))
              .groupValue,
          'best');
    });
  }

  testWidgets('Windows toolbar retains drag and menu actions', (tester) async {
    if (!isWindows) return;
    await showToolbar(tester);
    for (final (edge, target) in [
      ('right', const Offset(790, 200)),
      ('bottom', const Offset(205, 595)),
      ('left', const Offset(5, 100)),
      ('top', const Offset(120, 5)),
    ]) {
      final grip = find.byWidgetPredicate((widget) =>
          widget is Icon &&
          (widget.icon == Icons.drag_indicator ||
              widget.icon == Icons.drag_handle));
      final drag = await tester.startGesture(tester.getCenter(grip));
      await drag.moveBy(const Offset(60, 60));
      await tester.pump();
      await drag.moveTo(target);
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(binding.edge, edge);
      final pos = tester.getCenter(grip);
      expect((pos - target).distance, lessThan(50));
      await tester.tap(find.text('聊天'));
      await tester.pumpAndSettle();
      expect(find.text('Text chat'), findsOneWidget);
      final popup = tester.getRect(find.text('Text chat'));
      final item = tester.getRect(find.text('聊天'));
      if (edge == 'right') expect(popup.right, lessThan(item.left));
      if (edge == 'left') expect(popup.left, greaterThan(item.right));
      await tester.tapAt(const Offset(400, 300));
      await tester.pumpAndSettle();
    }
  });
}
