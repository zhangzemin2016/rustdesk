import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The outline icons from the Windows desktop design, on a 24-unit grid.
enum CenterGlyph {
  logo('M3 7h17l-5-5M21 17H4l5 5'),
  desk('M4 4h16q2 0 2 2v10q0 2-2 2H4q-2 0-2-2V6q0-2 2-2M12 18v4M7 22h10'),
  laptop('M4 17V6q0-2 2-2h12q2 0 2 2v11M2 17h20l-1 3H3z'),
  gear(
      'M9 4l.6-2h4.8l.6 2 2 .9 2.2-.6 2.4 4.1-1.7 1.7v3.8l1.7 1.7-2.4 4.1-2.2-.6-2 .9-.6 2H9.6L9 20l-2-.9-2.2.6-2.4-4.1 1.7-1.7v-3.8L2.4 8.4l2.4-4.1 2.2.6z M15.6 12a3.6 3.6 0 1 1-7.2 0 3.6 3.6 0 1 1 7.2 0'),
  install('M12 2v13m-5-5 5 5 5-5M3 15v4q0 2 2 2h14q2 0 2-2v-4'),
  min('M5 12h14'),
  max('M5 5h14v14H5z'),
  x('M5 5l14 14M19 5 5 19'),
  plus('M12 3v18M3 12h18'),
  next('M3 12h17m-6-6 6 6-6 6'),
  refresh('M20 4v6h-6m6 0a8.4 8.4 0 1 0-.7 6'),
  more('M5 12h.1M12 12h.1M19 12h.1'),
  copy('M9 9h11v13H9zM15 6V2H4v13h2'),
  eye('M2 12Q12-3 22 12 12 27 2 12M15 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0'),
  hide(
      'M2 2l20 20M9 5.8Q16 3 22 12l-3 3.5M6 7Q3.5 9 2 12q6 9 14 5.5M10 10a3 3 0 0 0 4 4'),
  lock('M5 10h14v11H5zM8 10V7a4 4 0 1 1 8 0v3M12 14v3'),
  shield('M12 2 3 6v5q0 7 9 11 9-4 9-11V6zM8 12l3 3 5-6'),
  info('M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0M12 11v6M12 7v.4'),
  globe(
      'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0M2 12h20M12 2q-9 10 0 20 9-10 0-20'),
  sliders(
      'M3 7h6m4 0h8M3 17h11m4 0h3M13 7a2 2 0 1 1-4 0 2 2 0 1 1 4 0M18 17a2 2 0 1 1-4 0 2 2 0 1 1 4 0'),
  folder('M2 6q0-2 2-2h5l3 3h8q2 0 2 2v9q0 2-2 2H4q-2 0-2-2z'),
  volume('M3 9h4l5-4v14l-5-4H3zM16 9q3 3 0 6M19 6q6 6 0 12'),
  user('M16 8a4 4 0 1 1-8 0 4 4 0 0 1 8 0 M4 21v-2q0-5 8-5t8 5v2'),
  keyboard(
      'M2 5h20v14H2z M5 9h.4M9 9h.4M13 9h.4M17 9h.4M5 12h.4M9 12h.4M13 12h.4M17 12h.4M8 15h8'),
  printer('M6 8V3h12v5M6 17H3V8h18v9h-3M6 14h12v7H6zM17 11h1'),
  star('M12 2l3.1 6.4 7 .9-5.1 5 1.3 7-6.3-3.4-6.3 3.4 1.3-7-5.1-5 7-.9Z'),
  grid('M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z'),
  list('M4 5h16M4 12h16M4 19h16'),
  phone('M7 2h10q1 0 1 1v18q0 1-1 1H7q-1 0-1-1V3q0-1 1-1zM11 19h2'),
  right('M9 6l6 6-6 6'),
  pen('M3 21l1-5L17 3l4 4L8 20zM14 6l4 4'),
  video('M2 5h14v14H2zM16 10l6-4v12l-6-4'),
  terminal('M3 5h18v14H3zM6 9l3 3-3 3m6 0h4');

  const CenterGlyph(this.path);
  final String path;

  Widget icon({double size = 19, Color? color, double? stroke}) {
    final weight = stroke ?? (this == more ? 4 : 1.7);
    return Builder(
        builder: (context) => SvgPicture.string(
              '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">'
              '<path fill="none" stroke="#000" stroke-linecap="round" stroke-linejoin="round" stroke-width="$weight" d="$path"/></svg>',
              width: size,
              height: size,
              excludeFromSemantics: true,
              colorFilter: ColorFilter.mode(
                  color ??
                      IconTheme.of(context).color ??
                      Theme.of(context).colorScheme.onSurface,
                  BlendMode.srcIn),
            ));
  }
}
