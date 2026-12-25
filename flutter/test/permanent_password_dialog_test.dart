import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/pages/desktop_home_page.dart';
import 'package:flutter_hbb/desktop/widgets/center_config_dialog.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart' hide isWindows;

class _Binding extends Fake implements RustdeskImpl {
  bool existing = false;
  bool preset = false;
  bool allowSave = true;
  final writes = <String>[];

  @override
  int mainMaxEncryptLen({dynamic hint}) => 128;
  @override
  Future<String> mainGetCommon({required String key, dynamic hint}) async =>
      ((key == 'local-permanent-password-set' && existing) ||
              (key == 'permanent-password-set' && (existing || preset)))
          .toString();
  @override
  Future<bool> mainSetPermanentPasswordWithResult(
      {required String password, dynamic hint}) async {
    writes.add(password);
    return allowSave;
  }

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
}

void main() {
  final binding = _Binding();
  setUpAll(() async {
    isTest = true;
    platformFFI.setBindingForTesting(binding);
    await initGlobalFFI();
  });
  Future<void> show(WidgetTester tester,
      {bool dark = false, VoidCallback? saved}) async {
    await tester.binding
        .setSurfaceSize(dark ? const Size(450, 410) : const Size(800, 630));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    binding.writes.clear();
    await tester.pumpWidget(MaterialApp(
        navigatorKey: globalKey,
        theme: dark ? MyTheme.darkTheme : MyTheme.lightTheme,
        home: const Scaffold()));
    addTearDown(gFFI.dialogManager.dismissAll);
    setPasswordDialog(notEmptyCallback: saved);
    await tester.pumpAndSettle();
    expect(find.byType(CenterConfigDialog), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
    for (final f in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(f.obscureText, isTrue);
      expect(f.maxLength, 128);
    }
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull);
    expect(find.byType(Chip), findsNothing);
  }

  testWidgets('new password uses the original validation and save callback',
      (tester) async {
    if (!isWindows) return;
    var saved = 0;
    await show(tester, saved: () => saved++);
    expect(find.text('Remove'), findsNothing);
    final fields = find.byType(TextField);
    await tester.tap(find.byTooltip('Show password').first);
    await tester.pump();
    expect(tester.widget<TextField>(fields.first).obscureText, isFalse);
    expect(tester.widget<TextField>(fields.last).obscureText, isTrue);
    await tester.enterText(fields.first, 'abc');
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    await tester.enterText(fields.first, '');
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
    await tester.enterText(fields.first, 'abc');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(binding.writes, isEmpty);
    expect(find.textContaining('Prompt'), findsOneWidget);
    await tester.enterText(fields.first, 'Example123');
    await tester.pump();
    expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(4));
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).last)
            .focusNode
            .hasFocus,
        isTrue);
    await tester.enterText(fields.last, 'different');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(binding.writes, isEmpty);
    expect(find.textContaining('The confirmation is not identical.'),
        findsOneWidget);
    await tester.enterText(fields.last, 'Example123');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(binding.writes, ['Example123']);
    expect(saved, 1);
    expect(find.byType(CenterConfigDialog), findsNothing);
  });

  testWidgets('local password remains removable in a compact dark dialog',
      (tester) async {
    if (!isWindows) return;
    binding.existing = true;
    binding.allowSave = false;
    await show(tester, dark: true);
    expect(find.text('password-hidden-tip'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Failed'), findsOneWidget);
    binding.allowSave = true;
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(binding.writes, ['', '']);
    expect(find.byType(CenterConfigDialog), findsNothing);
  });

  testWidgets('preset password cannot be removed and Escape cancels',
      (tester) async {
    if (!isWindows) return;
    binding.existing = false;
    binding.preset = true;
    await show(tester);
    expect(find.text('preset-password-in-use-tip'), findsOneWidget);
    expect(find.text('Remove'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(binding.writes, isEmpty);
    expect(find.byType(CenterConfigDialog), findsNothing);
  });
}
