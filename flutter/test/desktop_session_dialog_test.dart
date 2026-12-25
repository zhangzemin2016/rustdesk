import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/desktop/widgets/center_config_dialog.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart' hide isWindows;

class _Binding extends Fake implements RustdeskImpl {
  bool? remembered;

  @override
  String mainGetLocalOption({required String key, dynamic hint}) => '';
  @override
  String getLocalFlutterOption({required String k, dynamic hint}) => '';
  @override
  String mainGetBuildinOption({required String key, dynamic hint}) => '';
  @override
  bool isDisableAb({dynamic hint}) => false;
  @override
  bool isIncomingOnly({dynamic hint}) => false;
  @override
  bool isDisableGroupPanel({dynamic hint}) => false;
  @override
  bool isDisableAccount({dynamic hint}) => false;

  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;

  @override
  Future<bool?> sessionGetRemember(
          {required SessionID sessionId, dynamic hint}) async =>
      false;

  @override
  Future<void> sessionLogin(
      {required SessionID sessionId,
      required String osUsername,
      required String osPassword,
      required String password,
      required bool remember,
      dynamic hint}) async {
    expectSync(password, 'test');
    expectSync(osUsername, isEmpty);
    expectSync(osPassword, isEmpty);
    remembered = remember;
  }
}

void main() {
  final binding = _Binding();
  final id = SessionID('00000000-0000-4000-8000-000000000001');
  setUpAll(() async {
    isTest = true;
    platformFFI.setBindingForTesting(binding);
    await initGlobalFFI();
  });

  for (final dark in [false, true]) {
    testWidgets('session password, retry and loading in dark mode = $dark',
        (tester) async {
      if (!isWindows) return;
      await tester.binding
          .setSurfaceSize(dark ? const Size(390, 300) : const Size(680, 520));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
          navigatorKey: globalKey,
          theme: dark ? MyTheme.darkTheme : MyTheme.lightTheme,
          home: const Scaffold(backgroundColor: Colors.black)));
      final manager = gFFI.dialogManager;
      addTearDown(manager.dismissAll);
      binding.remembered = null;
      wrongPasswordDialog(
          id, manager, 're-input-password', 'Password error', 'Try again');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byType(CenterConfigDialog), findsOneWidget);
      expect(
          tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
      expect(
          tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
          isNull);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).obscureText,
          isFalse);
      await tester.tap(find.text('Remember password'));
      await tester.enterText(find.byType(TextField), 'test');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(binding.remembered, isTrue);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byTooltip('Cancel'), findsOneWidget);
      manager.dismissAll();
      await tester.pumpAndSettle();
    });
  }
}
