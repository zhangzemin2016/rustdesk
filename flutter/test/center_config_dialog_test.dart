import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/desktop/widgets/device_center.dart';
import 'package:flutter_hbb/desktop/widgets/center_config_dialog.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets(
        'configuration dialog keeps caption accessible and cancels without saving ($dark)',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(680, 520));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var saved = 0, closed = 0, windowClose = 0, background = 0;
      final portal = OverlayPortalController();
      await tester.pumpWidget(MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: CenterTheme(
              child: Scaffold(
                  body: OverlayPortal(
                      controller: portal,
                      overlayChildBuilder: (_) => CenterConfigDialog(
                          title: 'ID 与中继服务器',
                          closeLabel: '关闭',
                          saveLabel: '保存',
                          onClose: () {
                            closed++;
                            portal.hide();
                          },
                          onSave: () {
                            saved++;
                          },
                          child: Column(
                              children: List.generate(
                                  6,
                                  (i) => TextField(
                                      decoration: InputDecoration(
                                          labelText: 'field $i'))))),
                      child: Column(children: [
                        Align(
                            alignment: Alignment.topRight,
                            child: IconButton(
                                onPressed: () {
                                  windowClose++;
                                },
                                icon: const Icon(Icons.close))),
                        Expanded(
                            child: GestureDetector(
                                onTap: () {
                                  background++;
                                },
                                behavior: HitTestBehavior.opaque,
                                child: const SizedBox.expand()))
                      ]))))));
      portal.show();
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(Dialog)).width, 680);
      expect(tester.getSize(find.byType(TextField).first).width,
          lessThanOrEqualTo(391));
      await tester.tapAt(const Offset(30, 140));
      expect(background, 0);
      await tester.tap(find.byIcon(Icons.close));
      expect(windowClose, 1);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(closed, 1);
      expect(saved, 0);
      expect(find.byType(Dialog), findsNothing);
      portal.show();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(closed, 2);
      expect(saved, 0);
      portal.show();
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存'));
      expect(saved, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
