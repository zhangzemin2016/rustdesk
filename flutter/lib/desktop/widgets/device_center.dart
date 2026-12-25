import 'package:flutter/material.dart';
import 'center_glyph.dart';
export 'center_glyph.dart';

/// Shared measurements and colors, scoped to the desktop center.
extension CenterStyle on BuildContext {
  bool get night => Theme.of(this).brightness == Brightness.dark;
  Color tone(int dark, int light) => Color(night ? dark : light);
  Color get subtle => tone(0xff99abbc, 0xff576f81);
  Color get selectedInk => tone(0xff61e4c0, 0xff086c59);
  Color get selectedFill => tone(0xff1e3c39, 0xffdcf4ee);
  bool get narrow => MediaQuery.sizeOf(this).width <= 885;
  bool get compact => MediaQuery.sizeOf(this).height < 660;
  double get centerTitleHeight => compact ? 51 : 60;
  EdgeInsets get centerInsets {
    final horizontal = MediaQuery.sizeOf(this).width <= 680
        ? 13.0
        : narrow
            ? 17.0
            : compact
                ? 21.0
                : 28.0;
    return EdgeInsets.fromLTRB(
        horizontal, compact ? 16 : 23, horizontal, compact ? 18 : 24);
  }

  TextStyle get pageTitle => TextStyle(
      fontSize: MediaQuery.sizeOf(this).width <= 640 ? 19 : 25,
      height: 1.4,
      fontWeight: FontWeight.w600,
      letterSpacing: .1);
}

/// Limits the desktop styling to the main window and its dialogs.
class CenterTheme extends StatelessWidget {
  final Widget child;
  const CenterTheme({super.key, required this.child});

  static const mint = Color(0xff61e4c0);
  static const ink = Color(0xff102d27);
  static bool active(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CenterScope>() != null;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final dark = context.night;
    final accent = context.tone(0xff61e4c0, 0xff087965);
    final primary = context.tone(0xff61e4c0, 0xff137e6c);
    final background = context.tone(0xff11171e, 0xfff5f8fa);
    final card = context.tone(0xff1b252f, 0xffffffff);
    final border = context.tone(0xff2a3641, 0xffdbe4e9);
    final text = context.tone(0xfff1f6fa, 0xff1d2f3b);
    final foreground = dark ? ink : Colors.white;
    final subdued = context.subtle;
    final secondary = context.tone(0xff202d37, 0xfff2f6f8);
    final controlBorder = context.tone(0xff344552, 0xffd7e1e9);
    final type = base.textTheme.apply(
        fontFamily: 'Segoe UI',
        fontFamilyFallback: const ['Microsoft YaHei UI', 'Microsoft YaHei'],
        bodyColor: text,
        displayColor: text);
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
    final outline = OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: controlBorder));
    final theme = base.copyWith(
      scaffoldBackgroundColor: background,
      textSelectionTheme: TextSelectionThemeData(
          cursorColor: accent,
          selectionColor: accent.withOpacity(.24),
          selectionHandleColor: accent),
      canvasColor: background,
      cardColor: card,
      dividerColor: border,
      splashFactory: NoSplash.splashFactory,
      hoverColor: context.tone(0x0bffffff, 0xffe0f3ee),
      iconTheme: base.iconTheme.copyWith(color: subdued),
      textTheme: type.copyWith(
          bodyMedium: type.bodyMedium?.copyWith(
              fontSize: 14,
              height: 1.4,
              fontWeight: FontWeight.w400,
              letterSpacing: 0)),
      colorScheme: base.colorScheme.copyWith(
          primary: accent,
          onPrimary: foreground,
          secondary: accent,
          onSecondary: foreground,
          surface: card,
          onSurface: text,
          onSurfaceVariant: subdued,
          background: background,
          outline: border,
          primaryContainer: context.selectedFill,
          onPrimaryContainer: context.selectedInk),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: foreground,
        elevation: 0,
        minimumSize: const Size(0, 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: type.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600, fontSize: 14, letterSpacing: 0),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        visualDensity: VisualDensity.standard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ).copyWith(
              backgroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.disabled)
                      ? context.tone(0xff24303b, 0xfff0f3f6)
                      : states.contains(WidgetState.hovered)
                          ? context.tone(0xff88f2d6, 0xff0a6859)
                          : primary))),
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
              foregroundColor: accent,
              shape: shape,
              minimumSize: const Size(0, 32),
              visualDensity: VisualDensity.standard,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              textStyle:
                  type.bodyMedium?.copyWith(fontSize: 14, letterSpacing: 0))),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
              foregroundColor: text,
              backgroundColor: secondary,
              side: BorderSide(color: controlBorder),
              padding: const EdgeInsets.symmetric(horizontal: 11),
              minimumSize: const Size(0, 32),
              visualDensity: VisualDensity.standard,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle:
                  type.bodyMedium?.copyWith(fontSize: 13, letterSpacing: 0),
              shape: shape)),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
          fillColor: context.tone(0xff111a23, 0xfff2f6f8),
          filled: true,
          enabledBorder: outline,
          border: outline,
          focusedBorder:
              outline.copyWith(borderSide: BorderSide(color: accent))),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      tooltipTheme: base.tooltipTheme
          .copyWith(waitDuration: const Duration(milliseconds: 450)),
    );
    return _CenterScope(child: Theme(data: theme, child: child));
  }
}

class _CenterScope extends InheritedWidget {
  const _CenterScope({required super.child});
  @override
  bool updateShouldNotify(_CenterScope oldWidget) => false;
}

BoxDecoration panelDecoration(BuildContext context,
        {double radius = 15, Color? fill, Color? border}) =>
    BoxDecoration(
      color: fill ?? Theme.of(context).cardColor,
      border: Border.all(color: border ?? Theme.of(context).dividerColor),
      borderRadius: BorderRadius.circular(radius),
      boxShadow: context.night
          ? null
          : const [
              BoxShadow(
                  color: Color(0x10124f62), offset: Offset(0, 2), blurRadius: 5)
            ],
    );

class DeviceCenterLayout extends StatelessWidget {
  final Widget header;
  final Widget devices;
  final Widget? identity;
  const DeviceCenterLayout(
      {super.key, required this.header, required this.devices, this.identity});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: context.centerInsets,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        Expanded(child: devices),
        if (identity != null) identity!,
      ]),
    );
  }
}

class CenterAction extends StatelessWidget {
  final IconData icon;
  final String hint;
  final VoidCallback? onPressed;
  const CenterAction(this.icon, this.hint, this.onPressed, {super.key});
  @override
  Widget build(BuildContext context) => IconButton(
        constraints: const BoxConstraints.tightFor(width: 32, height: 32),
        hoverColor: context.tone(0x1161e4c0, 0xffe0f3ee),
        icon: switch (icon) {
          Icons.visibility_outlined => CenterGlyph.eye.icon(),
          Icons.visibility_off_outlined => CenterGlyph.hide.icon(),
          Icons.refresh => CenterGlyph.refresh.icon(),
          Icons.copy_outlined => CenterGlyph.copy.icon(),
          Icons.close => CenterGlyph.x.icon(),
          _ => Icon(icon, size: 19),
        },
        padding: EdgeInsets.zero,
        tooltip: hint,
        onPressed: onPressed,
      );
}

class MaskedCode extends StatefulWidget {
  final String code;
  final String reveal;
  final String hide;
  const MaskedCode(
      {super.key,
      required this.code,
      this.reveal = 'Show',
      this.hide = 'Hide'});
  @override
  State<MaskedCode> createState() => _MaskedCodeState();
}

class _MaskedCodeState extends State<MaskedCode> {
  bool visible = false;
  @override
  void didUpdateWidget(MaskedCode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.code != oldWidget.code) visible = false;
  }

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.code.isEmpty
                      ? '—'
                      : visible
                          ? widget.code
                          : '••••••',
                  style: TextStyle(
                      fontSize: visible
                          ? 23
                          : context.compact
                              ? 19
                              : 22,
                      letterSpacing: visible
                          ? 2
                          : context.narrow
                              ? 3
                              : 4,
                      fontWeight: FontWeight.w500,
                      color: visible
                          ? context.tone(0xfff1f6fa, 0xff284452)
                          : context.tone(0xff78ebcb, 0xff087965)),
                ))),
        SizedBox(width: context.narrow ? 8 : 16),
        CenterAction(
            visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            visible ? widget.hide : widget.reveal,
            widget.code.isEmpty
                ? null
                : () => setState(() => visible = !visible)),
      ]);
}

class DeviceGrid extends StatelessWidget {
  final int count;
  final IndexedWidgetBuilder builder;
  final ScrollController? controller;
  const DeviceGrid(
      {super.key, required this.count, required this.builder, this.controller});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, size) {
        final gap = context.narrow ? 11.0 : 16.0;
        final columns = size.maxWidth < 400
            ? 1
            : size.maxWidth < 606
                ? 2
                : 3;
        final wall = context.compact ? 110.0 : 144.0;
        return GridView.builder(
          controller: controller,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: gap,
            mainAxisSpacing: gap,
            mainAxisExtent: wall + (context.compact ? 101 : 110),
          ),
          itemBuilder: builder,
          itemCount: count,
        );
      });
}
