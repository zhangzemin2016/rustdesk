import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/desktop/widgets/device_center.dart';
import 'package:flutter_hbb/desktop/widgets/device_tile.dart';
import 'package:flutter_hbb/desktop/widgets/center_settings.dart';

void main() {
  testWidgets('settings show only the selected value and fit long device names',
      (tester) async {
    const name = 'Microphone array with an unusually long hardware device name';
    final choices = {'a': 'Default', 'b': name};
    var value = 'a';
    await tester.pumpWidget(MaterialApp(
        home: CenterTheme(
            child: Scaffold(
      body: SizedBox(
          width: 360,
          child: StatefulBuilder(
              builder: (_, refresh) => CenterGroup('Audio', [
                    CenterRow(
                        'Input device',
                        CenterSelect(choices, value,
                            (key) => refresh(() => value = key))),
                  ]))),
    ))));
    expect(tester.getSize(find.byType(CenterSelect)).width, lessThan(150));
    await tester.tap(find.text('Default').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
    expect(value, 'b');
    expect(tester.getSize(find.byType(CenterSelect)).width,
        lessThanOrEqualTo(165));
    expect(tester.takeException(), isNull);
  });
  for (final dark in [false, true]) {
    testWidgets(
        'settings rows and locked selectors in ${dark ? 'dark' : 'light'} mode',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: const CenterTheme(
              child: Scaffold(
            body: SizedBox(
                width: 390,
                child: CenterGroup('访问权限', [
                  Offstage(child: Text('隐藏选项')),
                  CenterRow('权限模式',
                      CenterSelect({'': '自定义', 'view': '仅共享屏幕'}, '', null)),
                  CenterSwitch('键盘与鼠标', true, null),
                ])),
          ))));
      expect(find.byType(Divider), findsOneWidget);
      expect(tester.getSize(find.byType(CenterSelect)).height, 35);
      expect(tester.getSize(find.byType(CenterRow).last).height, 54);
      final card = tester.widget<Container>(find
          .descendant(
              of: find.byType(CenterGroup), matching: find.byType(Container))
          .first);
      final panel = card.decoration! as BoxDecoration;
      expect(panel.color, Color(dark ? 0xff19222b : 0xffffffff));
      expect(panel.borderRadius, BorderRadius.circular(13));
      await tester.tap(find.text('自定义'));
      await tester.pumpAndSettle();
      expect(find.text('仅共享屏幕'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('settings retain the selected mode and respect fixed options',
      (tester) async {
    var selected = 'system';
    var enabled = false;
    await tester.pumpWidget(MaterialApp(
        home: CenterTheme(
            child: Scaffold(
      body: SizedBox(
          width: 340,
          child: StatefulBuilder(
              builder: (context, refresh) => CenterGroup('外观', [
                    CenterRow(
                        '主题',
                        CenterChoices(const {
                          'light': '浅色',
                          'dark': '深色',
                          'system': '跟随系统'
                        }, selected, (next) => refresh(() => selected = next))),
                    CenterSwitch('固定选项', true, null),
                    CenterSwitch(
                        '启用', enabled, (next) => refresh(() => enabled = next)),
                  ]))),
    ))));
    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(selected, 'dark');
    await tester.tap(find.text('启用'));
    await tester.pumpAndSettle();
    expect(enabled, isTrue);
    final fixed =
        find.ancestor(of: find.text('固定选项'), matching: find.byType(InkWell));
    expect(tester.widget<InkWell>(fixed).onTap, isNull);
    expect(tester.takeException(), isNull);
  });
  for (final dark in [false, true]) {
    testWidgets('V2 palette and geometry in ${dark ? 'dark' : 'light'} mode',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: dark ? ThemeData.dark() : ThemeData.light(),
        home: CenterTheme(
            child: Scaffold(
                body: DeviceCenterLayout(
          header: Align(
              alignment: Alignment.centerLeft,
              child: ElevatedButton(
                  onPressed: () {}, child: const Text('Connect'))),
          devices: const SizedBox.shrink(),
        ))),
      ));
      final context = tester.element(find.byType(DeviceCenterLayout));
      final theme = Theme.of(context);
      final primary = theme.elevatedButtonTheme.style!;
      expect(
          theme.scaffoldBackgroundColor, Color(dark ? 0xff11171e : 0xfff5f8fa));
      expect(primary.backgroundColor!.resolve({}),
          Color(dark ? 0xff61e4c0 : 0xff137e6c));
      expect(primary.foregroundColor!.resolve({}),
          Color(dark ? 0xff102d27 : 0xffffffff));
      expect(tester.getSize(find.byType(ElevatedButton)).height, 40);
      expect(theme.textTheme.bodyMedium!.fontFamily, 'Segoe UI');
      expect(
          tester.getTopLeft(find.byType(ElevatedButton)), const Offset(17, 16));
    });
  }
  for (final brightness in Brightness.values) {
    testWidgets('responsive device grid keeps actions separate in $brightness',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(896, 400);
      addTearDown(tester.view.reset);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      var connected = -1;
      var menu = -1;
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: CenterTheme(
            child: Scaffold(
                body: DeviceGrid(
          count: 3,
          controller: scroll,
          builder: (_, i) => DeviceTile(
            name: 'Device $i',
            platform: ['Windows', 'macOS', 'Linux'][i],
            online: i != 2,
            status: i == 2 ? 'Offline' : 'Online',
            connectLabel: 'Connect',
            note: 'A note that is longer than a single line on narrow screens',
            favorite: true,
            details: 'Details',
            onConnect: () => connected = i,
            menu: IconButton(
                icon: const Icon(Icons.more_horiz), onPressed: () => menu = i),
          ),
        ))),
      ));
      expect(tester.getTopLeft(find.text('Device 0')).dy,
          tester.getTopLeft(find.text('Device 2')).dy);
      expect(scroll.position.maxScrollExtent, 0);
      await tester.tap(find.byIcon(Icons.more_horiz).first);
      expect(menu, 0);
      expect(connected, -1);
      await tester.tap(find.text('Connect').at(1));
      expect(connected, 1);
      tester.view.physicalSize = const Size(590, 400);
      await tester.pumpAndSettle();
      expect(scroll.position.maxScrollExtent, greaterThan(0));
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('scrolls only devices, and short lists fit without scrolling',
      (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Widget page(int count) => MaterialApp(
            home: Scaffold(
                body: DeviceCenterLayout(
          header: const Text('header'),
          devices: ListView.builder(
              controller: controller,
              itemCount: count,
              itemBuilder: (_, i) =>
                  SizedBox(height: 100, child: Text('device $i'))),
          identity: const Text('identity'),
        )));
    await tester.pumpWidget(page(1));
    expect(controller.position.maxScrollExtent, 0);
    await tester.pumpWidget(page(20));
    final top = tester.getTopLeft(find.text('header'));
    final bottom = tester.getTopLeft(find.text('identity'));
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(0));
    expect(tester.getTopLeft(find.text('header')), top);
    expect(tester.getTopLeft(find.text('identity')), bottom);
  });

  testWidgets('temporary code is masked by default and after renewal',
      (tester) async {
    Widget page(String code) =>
        MaterialApp(home: Scaffold(body: MaskedCode(code: code)));
    await tester.pumpWidget(page('123456'));
    expect(find.text('123456'), findsNothing);
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    expect(find.text('123456'), findsOneWidget);
    await tester.pumpWidget(page('987654'));
    expect(find.text('987654'), findsNothing);
  });
}
