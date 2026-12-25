import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart' show isTest;
import 'package:flutter_hbb/desktop/pages/install_page.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';

class _InstallBinding extends Fake implements RustdeskImpl {
  int portableLaunches = 0;
  bool setup = false;
  @override
  String mainGetAppNameSync({dynamic hint}) => 'RustDesk';

  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name == 'Settings' ? '设置' : name;
  @override
  String mainGetLocalOption({required String key, dynamic hint}) => '';
  @override
  String getLocalFlutterOption({required String k, dynamic hint}) => '';
  @override
  bool isIncomingOnly({dynamic hint}) => false;
  @override
  bool isOutgoingOnly({dynamic hint}) => false;
  @override
  bool mainIsInstalled({dynamic hint}) => true;
  @override
  String installInstallPath({dynamic hint}) => r'C:\Program Files\RustDesk';
  @override
  String installInstallOptions({dynamic hint}) => '{}';
  @override
  bool installShowRunWithoutInstall({dynamic hint}) => setup;
  @override
  Future<void> installRunWithoutInstall({dynamic hint}) async {
    portableLaunches++;
  }
}

void main() {
  final binding = _InstallBinding();
  setUpAll(() {
    isTest = true;
    platformFFI.setBindingForTesting(binding);
  });
  for (final dark in [false, true]) {
    testWidgets(
        'installer keeps two aligned actions and original options in ${dark ? "dark" : "light"} mode',
        (tester) async {
      binding.setup = dark;
      binding.portableLaunches = 0;
      await tester.binding.setSurfaceSize(const Size(800, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: const InstallPage()));
      await tester.pumpAndSettle();
      final later = find.widgetWithText(TextButton, '暂不安装');
      final install = find.widgetWithText(ElevatedButton, '同意并安装');
      final browse = find.widgetWithText(OutlinedButton, '更改');
      expect(find.byType(OutlinedButton), findsOneWidget);
      expect(find.byType(Checkbox), findsNWidgets(3));
      expect(
          tester
              .widgetList<Checkbox>(find.byType(Checkbox))
              .map((box) => box.value),
          [true, true, false]);
      expect(tester.getCenter(later).dy, tester.getCenter(install).dy);
      expect(tester.getSize(later).height, 40);
      expect(tester.getSize(install).height, 40);
      final path = find.byKey(const ValueKey('installationPath'));
      expect(tester.getSize(path).height, tester.getSize(browse).height);
      expect(tester.getCenter(find.byType(TextField)).dy,
          closeTo(tester.getCenter(browse).dy, 1));
      if (!binding.setup) {
        await tester.tap(later);
        await tester.pump();
        expect(binding.portableLaunches, 1);
      }
      await tester.binding.setSurfaceSize(const Size(360, 440));
      await tester.pumpAndSettle();
      expect(tester.getCenter(later).dy, tester.getCenter(install).dy);
      expect(tester.takeException(), isNull);
    });
  }
}
