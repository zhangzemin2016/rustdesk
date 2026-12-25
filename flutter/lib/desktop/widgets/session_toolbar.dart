import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'device_center.dart';

/// Presentation only. Dock position belongs to the session.
class SessionToolbar extends StatefulWidget {
  const SessionToolbar({
    super.key,
    required this.edge,
    required this.folded,
    required this.dragging,
    required this.onFold,
    required this.grip,
    required this.children,
    required this.end,
  });

  // Text buttons keep their text upright when the toolbar changes edges.
  // Use the laid-out button sizes instead of rotating the horizontal bounds.
  static Size? measure(BuildContext grip, Axis axis) =>
      grip.findAncestorStateOfType<_SessionToolbarState>()?._measure(axis);

  final Alignment edge;
  final bool folded, dragging;
  final ValueChanged<bool> onFold;
  final Widget grip, end;
  final List<Widget> children;

  @override
  State<SessionToolbar> createState() => _SessionToolbarState();
}

class _SessionToolbarState extends State<SessionToolbar> {
  final _scroll = ScrollController();
  final _actionsKey = GlobalKey();

  void _scrollRow(PointerSignalEvent event) {
    if (event is! PointerScrollEvent ||
        event.scrollDelta.dy == 0 ||
        !_scroll.hasClients ||
        _scroll.position.maxScrollExtent <= 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (_scroll.hasClients) {
        _scroll.position.pointerScroll(event.scrollDelta.dy);
      }
    });
  }

  final _endKey = GlobalKey();

  Size? _measure(Axis axis) {
    final actions = _actionsKey.currentContext?.findRenderObject();
    final end = _endKey.currentContext?.findRenderObject();
    if (actions is! RenderFlex || end is! RenderBox) return null;
    final horizontal = axis == Axis.horizontal;
    final sizes = [
      horizontal ? const Size(24, 32) : const Size(42, 22),
      ...actions.getChildrenAsList().map((child) => child.size),
      end.size,
    ];
    double width = 0, height = 0;
    for (final size in sizes) {
      width = horizontal ? width + size.width : math.max(width, size.width);
      height =
          horizontal ? math.max(height, size.height) : height + size.height;
    }
    return Size(width + 10, height + 10);
  }

  Timer? _timer;
  bool _inside = false;
  final _menus = <MenuController>{};

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(SessionToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.dragging != oldWidget.dragging ||
        widget.folded != oldWidget.folded) {
      _schedule();
    }
  }

  void _schedule() {
    _timer?.cancel();
    if (!mounted ||
        _inside ||
        widget.dragging ||
        widget.folded ||
        _menus.isNotEmpty) return;
    _timer = Timer(const Duration(seconds: 1), () {
      if (mounted) widget.onFold(true);
    });
  }

  void _menuChanged(MenuController menu, bool open) {
    if (open) {
      _menus.add(menu);
    } else {
      _menus.remove(menu);
    }
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = widget.edge.y != 0;
    final axis = horizontal ? Axis.horizontal : Axis.vertical;
    final radius = BorderRadius.circular(12);
    final accent = context.selectedInk;
    final tab = SizedBox(
        width: horizontal ? 62 : 19,
        height: horizontal ? 19 : 62,
        child: Align(
            alignment: widget.edge,
            child: Container(
                width: horizontal ? 58 : 10,
                height: horizontal ? 10 : 58,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: context.tone(0xff1c2b36, 0xfff8fcfd),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: context.tone(0xff445764, 0xffb8cad1))),
                child: Container(
                    width: horizontal ? 29 : 3,
                    height: horizontal ? 3 : 29,
                    decoration:
                        BoxDecoration(color: accent, borderRadius: radius)))));
    return MouseRegion(
      onEnter: (_) {
        _inside = true;
        _timer?.cancel();
        if (widget.folded) widget.onFold(false);
      },
      onExit: (_) {
        _inside = false;
        _schedule();
      },
      child: AnimatedSize(
        alignment: widget.edge,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: widget.folded
            ? tab
            : Material(
                elevation: 5,
                shadowColor: Colors.black38,
                color: context.tone(0xff1a242e, 0xfffcfefe),
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                    borderRadius: radius,
                    side: BorderSide(
                        color: context.tone(0xff394855, 0xffd4e1e6))),
                child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Flex(
                        direction: axis,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          widget.grip,
                          Flexible(
                              child: Listener(
                                  onPointerSignal:
                                      horizontal ? _scrollRow : null,
                                  child: SingleChildScrollView(
                                      controller: _scroll,
                                      scrollDirection: axis,
                                      child: Flex(
                                          key: _actionsKey,
                                          direction: axis,
                                          mainAxisSize: MainAxisSize.min,
                                          children: widget.children)))),
                          KeyedSubtree(key: _endKey, child: widget.end),
                        ])),
              ),
      ),
    );
  }
}

/// A top-level action, optionally anchoring the original RustDesk menu.
class SessionTool extends StatefulWidget {
  const SessionTool(this.label,
      {super.key,
      this.tooltip,
      this.onPressed,
      this.active = false,
      this.danger = false,
      this.menuBuilder,
      this.menuStyle});
  final String label;
  final String? tooltip;
  final VoidCallback? onPressed;
  final bool active, danger;
  final List<Widget> Function()? menuBuilder;
  final MenuStyle? menuStyle;

  @override
  State<SessionTool> createState() => _SessionToolState();
}

class _SessionToolState extends State<SessionTool> {
  final _controller = MenuController();
  _SessionToolbarState? _toolbar;
  bool _open = false;

  void _menuChanged(bool open) {
    _toolbar?._menuChanged(_controller, open);
    if (mounted && _open != open) setState(() => _open = open);
  }

  @override
  void dispose() {
    if (_open) _toolbar?._menuChanged(_controller, false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _toolbar = context.findAncestorStateOfType<_SessionToolbarState>();
    final active = widget.active || _open;
    final fg = widget.danger
        ? context.tone(0xffff959b, 0xffb22d40)
        : active
            ? context.selectedInk
            : context.tone(0xffeff5f8, 0xff233e4c);
    final bg = widget.danger
        ? context.tone(0xff422a34, 0xffffebee)
        : active
            ? context.selectedFill
            : Colors.transparent;
    final button = TextButton(
        style: TextButton.styleFrom(
            foregroundColor: fg,
            backgroundColor: bg,
            minimumSize: const Size(44, 32),
            visualDensity: VisualDensity.standard,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
            padding: const EdgeInsets.symmetric(horizontal: 9),
            textStyle: const TextStyle(
                fontFamily: 'Segoe UI',
                fontFamilyFallback: ['Microsoft YaHei UI', 'Microsoft YaHei'],
                fontSize: 13,
                height: 1.35,
                fontWeight: FontWeight.w500)),
        onPressed: widget.menuBuilder == null
            ? widget.onPressed
            : () {
                if (_controller.isOpen) {
                  _controller.close();
                } else {
                  _controller.open();
                }
              },
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(widget.label, maxLines: 1),
          if (widget.menuBuilder != null) ...[
            const SizedBox(width: 3),
            Icon(
                _open
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                size: 15)
          ]
        ]));
    Widget child = widget.tooltip == null
        ? button
        : Tooltip(
            message: widget.tooltip!,
            waitDuration: const Duration(milliseconds: 650),
            child: button);
    if (widget.menuBuilder != null) {
      final edge = _toolbar?.widget.edge;
      final right = edge == Alignment.centerRight;
      final side = right || edge == Alignment.centerLeft;
      final direction = Directionality.of(context);
      // Anchor on the inward side while preserving the language direction
      // of the button and menu items.
      Widget content(Widget child) =>
          Directionality(textDirection: direction, child: child);
      child = Directionality(
          textDirection: right ? TextDirection.rtl : TextDirection.ltr,
          child: MenuAnchor(
            alignmentOffset:
                side ? Offset(right ? -12 : 12, 0) : const Offset(0, 9),
            controller: _controller,
            consumeOutsideTap: true,
            onOpen: () => _menuChanged(true),
            onClose: () => _menuChanged(false),
            style: (widget.menuStyle ?? const MenuStyle()).copyWith(
                alignment: right
                    ? Alignment.topLeft
                    : side
                        ? Alignment.topRight
                        : Alignment.bottomLeft,
                elevation: const WidgetStatePropertyAll(6),
                shape: WidgetStatePropertyAll(RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10))),
                backgroundColor: WidgetStatePropertyAll(
                    context.tone(0xff1b252f, 0xffffffff)),
                surfaceTintColor:
                    const WidgetStatePropertyAll(Colors.transparent)),
            // RustDesk menu items capture the current session options. Build
            // them on each open, including after a shortcut changed a setting.
            menuChildren: _open
                ? widget.menuBuilder!().map(content).toList()
                : const <Widget>[],
            child: content(child),
          ));
    }
    return Padding(padding: const EdgeInsets.all(1), child: child);
  }
}
