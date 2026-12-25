import 'package:flutter/material.dart';
import 'device_center.dart';

class CenterGroup extends StatelessWidget {
  const CenterGroup(this.title, this.children, {this.suffix, super.key});
  final String title;
  final List<Widget> children;
  final List<Widget>? suffix;

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 21),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 15,
                      height: 1.33,
                      fontWeight: FontWeight.w600))),
          ...?suffix,
        ]),
        const SizedBox(height: 11),
        Container(
            decoration: panelDecoration(context,
                radius: 13, fill: context.tone(0xff19222b, 0xffffffff)),
            padding: EdgeInsets.symmetric(horizontal: context.narrow ? 14 : 17),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, item) in children
                      .where((w) => w is! Offstage || !w.offstage)
                      .indexed) ...[
                    if (index > 0) const Divider(height: 1, thickness: 1),
                    item,
                  ],
                ])),
      ]));
}

class CenterRow extends StatelessWidget {
  const CenterRow(this.label, this.control,
      {super.key, this.note, this.onNoteTap});
  final VoidCallback? onNoteTap;
  final String label;
  final String? note;
  final Widget control;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, size) {
        final stacked = control is CenterChoices && size.maxWidth < 390;
        return Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        Text(label),
                        const SizedBox(height: 8),
                        FittedBox(fit: BoxFit.scaleDown, child: control)
                      ])
                : Row(children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(label,
                              style:
                                  const TextStyle(fontSize: 14, height: 1.35)),
                          if (note != null)
                            Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: InkWell(
                                    onTap: onNoteTap,
                                    child: Text(note!,
                                        style: TextStyle(
                                            fontSize: 12,
                                            height: 1.58,
                                            color: context.subtle,
                                            decoration: onNoteTap == null
                                                ? null
                                                : TextDecoration.underline)))),
                        ])),
                    SizedBox(width: context.narrow ? 10 : 16),
                    if (control is CenterSelect)
                      ConstrainedBox(
                          constraints:
                              BoxConstraints(maxWidth: size.maxWidth * .5),
                          child: control)
                    else
                      control,
                  ]));
      });
}

class CenterSwitch extends StatelessWidget {
  const CenterSwitch(this.label, this.value, this.onChanged,
      {super.key, this.note});
  final String? note;
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final track = value
        ? context.tone(0xff61e4c0, 0xff118670)
        : context.tone(0xff465462, 0xffafbfca);
    final thumb =
        value && context.night ? const Color(0xff0c3029) : Colors.white;
    return Semantics(
        toggled: value,
        enabled: enabled,
        child: Opacity(
            opacity: enabled ? 1 : .6,
            child: InkWell(
                onTap: enabled ? () => onChanged!(!value) : null,
                borderRadius: BorderRadius.circular(8),
                child: CenterRow(
                    label,
                    note: note,
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 40,
                      height: 22,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                          color: track,
                          borderRadius: BorderRadius.circular(11)),
                      alignment:
                          value ? Alignment.centerRight : Alignment.centerLeft,
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                              color: thumb, shape: BoxShape.circle),
                          child: const SizedBox.square(dimension: 16)),
                    )))));
  }
}

class CenterChoices extends StatelessWidget {
  const CenterChoices(this.choices, this.value, this.onChanged, {super.key});
  final Map<String, String> choices;
  final String value;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => Container(
      decoration: BoxDecoration(
          color: context.tone(0xff101821, 0xfff2f6f8),
          border: Border.all(color: context.tone(0xff2a3741, 0xffd7e1e9)),
          borderRadius: BorderRadius.circular(9)),
      padding: const EdgeInsets.all(3),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final choice in choices.entries) ...[
          if (choice.key != choices.keys.first) const SizedBox(width: 3),
          Semantics(
              selected: value == choice.key,
              child: TextButton(
                  style: TextButton.styleFrom(
                      minimumSize: const Size(0, 29),
                      padding: EdgeInsets.symmetric(
                          horizontal: context.narrow ? 9 : 13),
                      backgroundColor: value == choice.key
                          ? context.tone(0xff21433e, 0xffffffff)
                          : Colors.transparent,
                      foregroundColor: value == choice.key
                          ? context.tone(0xff78edcd, 0xff086c59)
                          : context.tone(0xffacbdcc, 0xff576f81),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6))),
                  onPressed:
                      onChanged == null ? null : () => onChanged!(choice.key),
                  child: Text(choice.value,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w400)))),
        ],
      ]));
}

class CenterSelect extends StatelessWidget {
  const CenterSelect(this.choices, this.value, this.onChanged, {super.key});
  final Map<String, String> choices;
  final String value;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
      enabled: onChanged != null && choices.isNotEmpty,
      position: PopupMenuPosition.under,
      initialValue: value,
      onSelected: onChanged,
      itemBuilder: (context) => [
            for (final item in choices.entries)
              PopupMenuItem<String>(
                  value: item.key,
                  height: 36,
                  child: Text(item.value, style: const TextStyle(fontSize: 13)))
          ],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Container(
          height: 35,
          padding: const EdgeInsets.only(left: 11, right: 7),
          decoration: BoxDecoration(
              color: context.tone(0xff111a23, 0xfff2f6f8),
              border: Border.all(color: context.tone(0xff364653, 0xffd7e1e9)),
              borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
                child: Text(choices[value] ?? value,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13))),
            Padding(
                padding: const EdgeInsets.only(left: 8),
                child: RotatedBox(
                    quarterTurns: 1,
                    child: CenterGlyph.right.icon(
                        size: 15,
                        color: Theme.of(context).colorScheme.onSurface))),
          ])));
}
