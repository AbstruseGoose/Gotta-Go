import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../theme.dart';
import '../util/format.dart';

/// Marker colours for writing on the stall.
const stallInks = <Color>[
  Color(0xFF1A1C2C), // black marker
  Color(0xFFC23440), // red
  Color(0xFF245EA0), // blue
  Color(0xFF24763A), // green
  Color(0xFF6B3FA0), // purple
  Color(0xFFB35A00), // orange
  Color(0xFF8A2A5E), // plum
  Color(0xFF3B3B3B), // pencil
];

/// The stall door: comments scrawled at slight angles in marker colours.
class StallWall extends StatelessWidget {
  const StallWall({
    super.key,
    required this.notes,
    required this.myId,
    required this.onLongPress,
  });

  final List<StallNote> notes;
  final String? myId;
  final void Function(StallNote) onLongPress;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final door = dark ? const Color(0xFF8E9AA8) : const Color(0xFFC9D2DA);
    return Container(
      decoration: BoxDecoration(
        color: door,
        border: Border.all(color: const Color(0xFF1A1C2C), width: 3),
      ),
      child: Stack(
        children: [
          // Door details: a hinge edge and a few scuffs.
          Positioned.fill(child: CustomPaint(painter: _DoorPainter(dark: dark))),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: notes.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'Nothing written here yet.\nBe the first.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: pixelBody, fontSize: 16, color: stallInks[7].withValues(alpha: 0.6)),
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final n in notes) _note(context, n)],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _note(BuildContext context, StallNote n) {
    // Stable per note: the same slant and offset every time.
    final r = math.Random(n.id.hashCode);
    final angle = (r.nextDouble() - 0.5) * 0.07;
    final indent = r.nextDouble() * 36;
    final ink = stallInks[n.ink.clamp(0, stallInks.length - 1)];
    final mine = n.userId == myId;
    return Padding(
      padding: EdgeInsets.only(left: indent, right: 36 - indent, top: 6, bottom: 10),
      child: Transform.rotate(
        angle: angle,
        child: GestureDetector(
          onLongPress: () => onLongPress(n),
          onSecondaryTap: () => onLongPress(n),
          child: Opacity(
            opacity: n.isHidden ? 0.4 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  n.body,
                  style: TextStyle(fontFamily: pixelBody, fontSize: 19, height: 1.15, color: ink),
                ),
                const SizedBox(height: 2),
                Text(
                  '— ${n.author?.username ?? 'someone'}${mine ? ' (you)' : ''}, ${timeAgo(n.createdAt)}'
                  '${n.isHidden ? ' · hidden' : ''}',
                  style: TextStyle(fontFamily: pixelBody, fontSize: 12, color: ink.withValues(alpha: 0.7)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DoorPainter extends CustomPainter {
  _DoorPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final shade = Paint()..color = const Color(0x22000000);
    // Inset panel line.
    canvas.drawRect(
      Rect.fromLTWH(6, 6, size.width - 12, size.height - 12),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x33000000),
    );
    // Hinges on the left edge.
    for (final y in [size.height * 0.12, size.height * 0.88 - 18]) {
      canvas.drawRect(Rect.fromLTWH(0, y, 6, 18), Paint()..color = const Color(0xFF5A6270));
    }
    // A few scuffs.
    final r = math.Random(7);
    for (var i = 0; i < 6; i++) {
      final x = r.nextDouble() * size.width;
      final y = r.nextDouble() * size.height;
      canvas.drawRect(Rect.fromLTWH(x, y, 3 + r.nextDouble() * 9, 3), shade);
    }
  }

  @override
  bool shouldRepaint(_DoorPainter old) => old.dark != dark;
}
