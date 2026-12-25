import 'dart:math' as math;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/material.dart';
import 'device_center.dart';

class DeviceTile extends StatelessWidget {
  const DeviceTile(
      {super.key,
      required this.name,
      required this.platform,
      required this.online,
      required this.status,
      required this.connectLabel,
      required this.onConnect,
      required this.menu,
      required this.details,
      this.favorite = false,
      this.note = ''});

  final String name, platform, status, connectLabel, details, note;
  final bool online, favorite;
  final VoidCallback onConnect;
  final Widget menu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final os = platform.toLowerCase();
    final mac = os.contains('mac') || os == 'ios';
    final linux = os.contains('linux');
    final mobile = os == 'android' || os == 'ios';
    final (glow, end, start, tint) = mac
        ? (
            const Color(0xff54549b),
            const Color(0xff302f67),
            const Color(0xff21284f),
            const Color(0xffc5ccff)
          )
        : linux
            ? (
                const Color(0xff5e4b52),
                const Color(0xff453842),
                const Color(0xff2d2836),
                const Color(0xffe0bca9)
              )
            : (
                const Color(0xff227678),
                const Color(0xff103d50),
                const Color(0xff123238),
                const Color(0xff9affeb)
              );
    final accent = online
        ? context.tone(0xff6fe7c6, 0xff086c59)
        : context.tone(0xff788897, 0xff92a0ac);
    final link = online
        ? context.tone(0xff1c3a37, 0xffdcf4ee)
        : context.tone(0xff24303b, 0xfff0f3f6);
    return DecoratedBox(
        decoration: panelDecoration(context,
            border: context.tone(0xff2d3944, 0xffdbe4e9)),
        child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 11, 11, 13),
            child: Column(children: [
              Expanded(
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                          decoration: BoxDecoration(
                              gradient: LinearGradient(
                                  begin: const Alignment(-1, -.65),
                                  end: const Alignment(1, .65),
                                  colors: [start, end])),
                          child: Stack(fit: StackFit.expand, children: [
                            DecoratedBox(
                                decoration: BoxDecoration(
                                    gradient: RadialGradient(
                                        center: const Alignment(0, .6),
                                        radius: 1.05,
                                        colors: [glow, glow.withOpacity(0)]))),
                            CustomPaint(painter: _GridLines(tint)),
                            if (mobile)
                              CenterGlyph.phone.icon(size: 70, color: tint)
                            else
                              _Monitor(
                                  mac: mac,
                                  linux: linux,
                                  tint: tint,
                                  start: start,
                                  glow: glow),
                            Positioned(
                                top: 10,
                                left: 10,
                                child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(6),
                                        color: const Color(0xa60b1a29)),
                                    child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                              width: 7,
                                              height: 7,
                                              decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: online
                                                      ? const Color(0xff69eec3)
                                                      : const Color(
                                                          0xffb6c2ce))),
                                          const SizedBox(width: 6),
                                          Text(status,
                                              style: const TextStyle(
                                                  color: Color(0xffedf6fa),
                                                  fontSize: 12,
                                                  height: 1.33)),
                                        ]))),
                            Positioned(
                                bottom: 9,
                                right: 11,
                                child: Text(platform,
                                    style:
                                        TextStyle(color: tint, fontSize: 11))),
                          ])))),
              SizedBox(
                  height: context.compact ? 43 : 49,
                  child: Row(children: [
                    const SizedBox(width: 4),
                    (mobile
                            ? CenterGlyph.phone
                            : mac
                                ? CenterGlyph.laptop
                                : CenterGlyph.desk)
                        .icon(color: context.tone(0xff9db2c4, 0xff576f81)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Tooltip(
                            message: details,
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Flexible(
                                        child: Text(name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize:
                                                    context.narrow ? 14 : 15,
                                                fontWeight: FontWeight.w500))),
                                    if (favorite) ...[
                                      const SizedBox(width: 8),
                                      CenterGlyph.star.icon(
                                          size: 15,
                                          color: context.tone(
                                              0xfff2c17e, 0xffc98629))
                                    ],
                                  ]),
                                  if (note.isNotEmpty)
                                    Text(note,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall),
                                ]))),
                    menu,
                  ])),
              SizedBox(
                  height: context.compact ? 34 : 37,
                  width: double.infinity,
                  child: TextButton(
                      style: TextButton.styleFrom(
                          foregroundColor: accent,
                          backgroundColor: link,
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8))),
                      onPressed: onConnect,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(connectLabel,
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w500)),
                        if (online) ...[
                          const SizedBox(width: 8),
                          CenterGlyph.next.icon(size: 16, color: accent),
                        ]
                      ]))),
            ])));
  }
}

class _GridLines extends CustomPainter {
  final Color tint;
  const _GridLines(this.tint);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = const LinearGradient(
        colors: [Colors.transparent, Color(0x15defaff), Colors.transparent],
      ).createShader(Offset.zero & size);
    for (double x = .5; x < size.width; x += 23) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = .5; y < size.height; y += 23) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    final scale = math.max(size.width / 300, size.height / 155);
    canvas.save();
    canvas.translate(
        (size.width - 300 * scale) / 2, (size.height - 155 * scale) / 2);
    canvas.scale(scale);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    for (double j = 0; j < 24; j++) {
      final curve = Path()
        ..moveTo(-20, 110 + j * 3)
        ..cubicTo(80, 8 + j * 3, 153, 205 - j * 5, 328, 23 + j * 3);
      canvas.drawPath(curve, stroke..color = tint.withOpacity(.05 + j * .006));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GridLines oldDelegate) => oldDelegate.tint != tint;
}

class _Monitor extends StatelessWidget {
  const _Monitor(
      {required this.mac,
      required this.linux,
      required this.tint,
      required this.start,
      required this.glow});
  final bool mac, linux;
  final Color tint, start, glow;
  String hex(Color c) => '#${c.value.toRadixString(16).substring(2)}';
  @override
  Widget build(BuildContext context) {
    final glyph = mac
        ? 'M6-11Q6-16 12-17Q11-11 6-10M1-8C4-8 9-13 14-7C8-4 9 3 15 5C9 18 8 13 2 13C-2 13-6 19-11 8C-17-5-10-13 1-8Z'
        : 'M-14 -11L-2 -13V-1H-14ZM0-13.4 14-16V-1H0ZM-14 1H-2V13L-14 11ZM0 1H14V16L0 13.4Z';
    final symbol = linux
        ? '<path fill="none" stroke="${hex(tint)}" stroke-width="3.2" d="M-13-8l9 8-9 8M1 9h12"/>'
        : '<path d="$glyph"/>';
    final stand = mac
        ? '<path d="M-67 39H67Q65 45 57 45H-57Q-65 45-67 39"/><path stroke="${hex(start)}" stroke-width="2" d="M-9 40h18"/>'
        : '<path d="M-8 36h16l2 11h-20Z" opacity=".78"/><path d="M-20 47h40" stroke="${hex(tint)}" stroke-width="3"/>';
    return SvgPicture.string('''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 155" stroke-linecap="round" stroke-linejoin="round">
<ellipse cx="150" cy="128" rx="68" ry="4" fill="#05151f" opacity=".24"/>
<g transform="translate(150 76)" fill="${hex(tint)}">
<rect x="-55" y="-33" width="110" height="71" rx="8" fill="#06111e" opacity=".2"/>
<rect x="-55" y="-36" width="110" height="71" rx="7" stroke="${hex(tint)}" stroke-width="2.2" fill="${hex(start)}"/>
<rect x="-51" y="-32" width="102" height="63" rx="4" fill="${hex(glow)}" opacity=".43"/>
<path fill="#fff" opacity=".055" d="M-51 -32H36L-36 31H-51Z"/>
<g transform="translate(0 -1)">$symbol</g>$stand</g></svg>''',
        fit: BoxFit.cover, excludeFromSemantics: true);
  }
}
