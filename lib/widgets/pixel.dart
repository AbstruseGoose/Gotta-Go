import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Draws a tiny pixel-art sprite from rows of characters.
/// Each character maps to a colour in [colors]; '.' is transparent.
class PixelSprite extends StatelessWidget {
  const PixelSprite({super.key, required this.rows, required this.colors, this.pixel = 2});

  final List<String> rows;
  final Map<String, Color> colors;
  final double pixel;

  @override
  Widget build(BuildContext context) {
    final w = rows.first.length * pixel;
    final h = rows.length * pixel;
    return CustomPaint(size: Size(w, h), painter: _SpritePainter(rows, colors, pixel));
  }
}

class _SpritePainter extends CustomPainter {
  _SpritePainter(this.rows, this.colors, this.pixel);
  final List<String> rows;
  final Map<String, Color> colors;
  final double pixel;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < rows.length; y++) {
      final row = rows[y];
      for (var x = 0; x < row.length; x++) {
        final c = colors[row[x]];
        if (c == null) continue;
        paint.color = c;
        canvas.drawRect(Rect.fromLTWH(x * pixel, y * pixel, pixel + 0.01, pixel + 0.01), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SpritePainter old) => old.colors != colors || old.pixel != pixel || old.rows != rows;
}

const _star = [
  '....#....',
  '...#y#...',
  '..#yyy#..',
  '##yyyyy##',
  '#yyyyyyy#',
  '.#yyyyy#.',
  '.#yy#yy#.',
  '#yy#.#yy#',
  '###...###',
];

/// Left half filled, right half empty.
const _halfStar = [
  '....#....',
  '...#ye#..',
  '..#yyee#.',
  '##yyyeeee',
  '#yyyyeeee',
  '.#yyyeee.',
  '.#yy#ee#.',
  '#yy#.#ee#',
  '###...###',
];

enum StarFill { full, half, empty }

class PixelStar extends StatelessWidget {
  const PixelStar({super.key, this.fill = StarFill.full, this.size = 18});
  final StarFill fill;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final empty = p.brightness == Brightness.dark ? const Color(0xFF3A3D52) : const Color(0xFFD9D8CF);
    final rows = fill == StarFill.half ? _halfStar : _star;
    return PixelSprite(
      rows: rows.map((r) => r.replaceAll('#', 'o')).toList(),
      colors: {
        'o': p.brightness == Brightness.dark ? const Color(0xFF000000) : const Color(0xFF1A1C2C),
        'y': fill == StarFill.empty ? empty : Palette.gold,
        'e': empty,
      },
      pixel: size / 9,
    );
  }
}

const _pin = [
  '...#####...',
  '..#ooooo#..',
  '.#ooooooo#.',
  '#ooowwwooo#',
  '#oowwwwwoo#',
  '#oowwwwwoo#',
  '#ooowwwooo#',
  '.#ooooooo#.',
  '..#ooooo#..',
  '...#ooo#...',
  '....#o#....',
  '.....#.....',
];

/// Map pin in the pixel style, filled with [color].
class PixelPin extends StatelessWidget {
  const PixelPin({super.key, required this.color, this.size = 36, this.blocked = false});
  final Color color;
  final double size;
  final bool blocked;

  @override
  Widget build(BuildContext context) {
    final rows = blocked
        ? _pin.map((r) => r.replaceAll('w', 'x')).toList()
        : _pin;
    return PixelSprite(
      rows: rows,
      colors: {
        '#': const Color(0xFF1A1C2C),
        'o': color,
        'w': const Color(0xFFF7F7F2),
        'x': const Color(0xFF1A1C2C),
      },
      pixel: size / 12,
    );
  }
}

const _toilet = [
  '..######......',
  '..#wwww#......',
  '..#wwww#......',
  '..######......',
  '..#wwww######.',
  '.##wwwwwwwwww#',
  '.#wwbbbbbbbbw#',
  '.#wwwwwwwwwww#',
  '..#wwwwwwwww#.',
  '...#wwwwwww#..',
  '....##www##...',
  '.....#www#....',
  '....#######...',
];

/// Little pixel toilet for logos and empty states.
class PixelToilet extends StatelessWidget {
  const PixelToilet({super.key, this.size = 48, this.color = const Color(0xFFF7F7F2)});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return PixelSprite(
      rows: _toilet,
      colors: {
        '#': const Color(0xFF1A1C2C),
        'w': color,
        'b': Palette.water,
      },
      pixel: size / 14,
    );
  }
}
