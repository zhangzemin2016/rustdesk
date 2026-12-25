import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'device_center.dart';

/// The native caption remains available while only the workspace is modal.
class CenterConfigDialog extends StatelessWidget {
  const CenterConfigDialog(
      {super.key,
      required this.title,
      required this.closeLabel,
      this.saveLabel = '',
      this.icon = CenterGlyph.globe,
      this.showFooter = true,
      this.reserveTitleBar = true,
      this.width = 445,
      required this.onClose,
      this.onSave,
      this.saveEnabled = true,
      required this.child,
      this.actions = const [],
      this.busy = false});
  final String title, closeLabel, saveLabel;
  final CenterGlyph icon;
  final bool showFooter, reserveTitleBar;
  final double width;
  final VoidCallback onClose;
  final VoidCallback? onSave;
  final List<Widget> actions;
  final bool busy, saveEnabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 625;
    final gap = compact ? 14.0 : 21.0;
    return Positioned.fill(
        top: reserveTitleBar ? context.centerTitleHeight + 1 : 0,
        child: Stack(fit: StackFit.expand, children: [
          ModalBarrier(
              dismissible: false, color: context.tone(0x96060b11, 0x42203647)),
          CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.escape): () {
                  if (!busy) onClose();
                }
              },
              child: FocusScope(
                  autofocus: true,
                  child: Dialog(
                      backgroundColor: context.tone(0xff1a242e, 0xffffffff),
                      surfaceTintColor: Colors.transparent,
                      elevation: 16,
                      shadowColor: Colors.black45,
                      insetPadding: const EdgeInsets.all(15),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                              color: context.tone(0xff394855, 0xffdbe4e9))),
                      child: SizedBox(
                          width: width,
                          child: Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 27, vertical: compact ? 16 : 24),
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _header(context),
                                    SizedBox(height: gap),
                                    Flexible(
                                        child: SingleChildScrollView(
                                            child: AbsorbPointer(
                                                absorbing: busy,
                                                child: Theme(
                                                    data: Theme.of(context)
                                                        .copyWith(
                                                            visualDensity:
                                                                VisualDensity
                                                                    .standard),
                                                    child: child)))),
                                    if (showFooter) ...[
                                      SizedBox(height: gap),
                                      if (busy)
                                        const LinearProgressIndicator(
                                            minHeight: 2)
                                      else
                                        const Divider(height: 1),
                                      SizedBox(height: compact ? 12 : 18),
                                      _footer(),
                                    ],
                                  ]))))))
        ]));
  }

  Widget _header(BuildContext context) => Row(children: [
        Container(
            width: 43,
            height: 43,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: context.tone(0xff20433e, 0xffdcf4ee),
                borderRadius: BorderRadius.circular(12)),
            child: icon.icon(size: 23, color: context.selectedInk)),
        const SizedBox(width: 12),
        Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 19, height: 1.3))),
        IconButton(
            tooltip: closeLabel,
            onPressed: busy ? null : onClose,
            icon: CenterGlyph.x.icon(size: 18, color: context.subtle))
      ]);
  Widget _footer() => Row(children: [
        Expanded(child: Row(children: actions)),
        OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(76, 39)),
            onPressed: busy ? null : onClose,
            child: Text(closeLabel)),
        if (onSave != null) ...[
          const SizedBox(width: 10),
          ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(82, 39)),
              onPressed: busy || !saveEnabled ? null : onSave,
              child: Text(saveLabel))
        ]
      ]);
}
