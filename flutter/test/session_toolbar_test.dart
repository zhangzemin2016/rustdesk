import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/widgets/session_toolbar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late bool folded, dragging;
  late Alignment edge;
  late StateSetter update;
  late int presses;
  setUp(() {
    folded = dragging = false;
    edge = Alignment.topCenter;
    presses = 0;
  });

  Future<void> mount(WidgetTester tester, {bool dark = false}) async {
    await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? ThemeData.dark() : ThemeData.light(),
        home: Scaffold(
          backgroundColor: const Color(0xff1268af),
          body: StatefulBuilder(builder: (context, setState) {
            update = setState;
            return Align(
                alignment: edge,
                child: SessionToolbar(
                  edge: edge,
                  folded: folded,
                  dragging: dragging,
                  onFold: (value) => setState(() => folded = value),
                  grip: const SizedBox(
                      width: 24,
                      height: 30,
                      child: Icon(Icons.drag_indicator, size: 18)),
                  children: [
                    SessionTool('控制',
                        tooltip: 'Control',
                        menuBuilder: () => [
                              MenuItemButton(
                                  onPressed: () => presses++,
                                  child: const Text('菜单选项'))
                            ]),
                    for (final label in ['画面', '键盘', '聊天'])
                      SessionTool(label,
                          menuBuilder: () => [
                                MenuItemButton(
                                    onPressed: () {}, child: const Text('选项'))
                              ]),
                    SessionTool('录制', onPressed: () {}),
                    SessionTool('全屏', onPressed: () {}),
                  ],
                  end: SessionTool('断开',
                      danger: true, onPressed: () => presses++),
                ));
          }),
        )));
  }

  testWidgets(
      'hover opens the edge tab and restarts a one-second timer on exit',
      (tester) async {
    await mount(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(400, 240));
    addTearDown(mouse.removePointer);
    await tester.pump(const Duration(milliseconds: 999));
    expect(folded, isFalse);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(folded, isTrue);
    await mouse.moveTo(const Offset(400, 12));
    await tester.pumpAndSettle();
    expect(find.text('断开'), findsOneWidget);
    await mouse.moveTo(const Offset(400, 200));
    await tester.pump(const Duration(milliseconds: 650));
    await mouse.moveTo(const Offset(400, 16));
    await tester.pump(const Duration(seconds: 2));
    expect(folded, isFalse);
    await mouse.moveTo(const Offset(400, 200));
    await tester.pump(const Duration(milliseconds: 999));
    expect(folded, isFalse);
    await tester.pump(const Duration(milliseconds: 1));
    expect(folded, isTrue);
  });

  testWidgets('opening a menu or dragging keeps the toolbar open',
      (tester) async {
    await mount(tester);
    await tester.tap(find.text('控制'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(folded, isFalse);
    await tester.tap(find.text('菜单选项'));
    await tester.pumpAndSettle();
    expect(presses, 1);
    update(() => dragging = true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(folded, isFalse);
    update(() => dragging = false);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(folded, isTrue);
  });

  testWidgets('actions remain reachable on all four edges in a small window',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(340, 270));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await mount(tester, dark: true);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(140, 18));
    addTearDown(mouse.removePointer);
    final before = tester.getCenter(find.text('全屏'));
    await tester.sendEventToBinding(const PointerScrollEvent(
        position: Offset(140, 18), scrollDelta: Offset(0, 240)));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('全屏')).dx, lessThan(before.dx));
    for (final next in [
      Alignment.topCenter,
      Alignment.centerRight,
      Alignment.bottomCenter,
      Alignment.centerLeft
    ]) {
      update(() => edge = next);
      await tester.pumpAndSettle();
      await mouse.moveTo(next.withinRect(const Rect.fromLTWH(5, 5, 330, 260)));
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byType(SessionToolbar));
      if (edge.y == -1) expect(rect.top, 0);
      if (edge.y == 1) expect(rect.bottom, 270);
      if (edge.x == -1) expect(rect.left, 0);
      if (edge.x == 1) expect(rect.right, 340);
      await tester.tap(find.text('断开'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(presses, 4);
  });
}
