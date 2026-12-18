import 'package:flutter_test/flutter_test.dart';
import 'package:gotta_go/avatar/avatar_art.dart';
import 'package:gotta_go/models.dart';
import 'package:gotta_go/widgets/player.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('avatar sheet', (tester) async {
    final avatars = <PlayerAvatar>[
      for (final m in modelArt.keys) PlayerAvatar(model: m),
      for (final c in avatarColors.keys) PlayerAvatar(color: c),
      for (final a in ['plunger', 'tp_tower', 'rubber_duck', 'fuzzy_seat', 'hall_monitor', 'crown'])
        PlayerAvatar(color: 'sky', addon: a),
      for (final b in backdropArt.keys) PlayerAvatar(backdrop: b),
      const PlayerAvatar(model: 'outhouse', color: 'avocado', addon: 'fuzzy_seat', backdrop: 'carpeted'),
      const PlayerAvatar(model: 'golden', addon: 'crown', backdrop: 'throne_room'),
    ];
    tester.view.physicalSize = const Size(1000, 600);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.white,
        body: Wrap(spacing: 6, runSpacing: 6, children: [
          for (final a in avatars) AvatarView(avatar: a, size: 90),
          for (final a in avatars.take(8)) AvatarView(avatar: a, size: 28),
        ]),
      ),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await expectLater(find.byType(Scaffold), matchesGoldenFile('avatars_flutter.png'));
  });
}
