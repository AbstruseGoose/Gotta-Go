import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gotta_go/avatar/throne.dart';
import 'package:gotta_go/avatar/throne_view.dart';
import 'package:gotta_go/models.dart';
import 'package:gotta_go/screens/throne_builder_screen.dart';
import 'package:gotta_go/state/app_state.dart';
import 'package:gotta_go/theme.dart';
import 'package:gotta_go/widgets/common.dart';
import 'package:gotta_go/widgets/pixel.dart';
import 'package:gotta_go/widgets/player.dart';
import 'package:material_ui/material_ui.dart';

Future<void> loadFonts() async {
  for (final (family, path) in const [
    (pixelDisplay, 'assets/fonts/PressStart2P-Regular.ttf'),
    (pixelBody, 'assets/fonts/PixelifySans-Variable.ttf'),
    ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
  ]) {
    try {
      final loader = FontLoader(family)..addFont(rootBundle.load(path));
      await loader.load();
    } catch (_) {}
  }
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump();
  }
}

Profile me(int pts) => Profile(
      id: 'me',
      username: 'JimP',
      role: UserRole.admin,
      points: pts,
      avatar: ThroneConfig.basic.withThrone('fifties'),
    );

Widget app(Palette p, Widget home, {Profile? profile}) => AppScope(
      state: AppState.offline(profile: profile),
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(p), home: home),
    );

final sample = [
  Bathroom.fromJson({'id': '1', 'name': 'Pilot Travel Center, Exit 122', 'latitude': 36.1, 'longitude': -84.1,
    'place_type': 'gas_station', 'access': 'public', 'avg_overall': 4.4, 'review_count': 12,
    'wheelchair_accessible': true, 'changing_table': true}),
  Bathroom.fromJson({'id': '2', 'name': 'Clinton City Park', 'latitude': 36.1, 'longitude': -84.1,
    'place_type': 'park', 'access': 'public', 'avg_overall': 3.2, 'review_count': 4}),
  Bathroom.fromJson({'id': '3', 'name': 'Downtown Diner', 'latitude': 36.1, 'longitude': -84.1,
    'place_type': 'restaurant', 'access': 'customers_only', 'avg_overall': 2.1, 'review_count': 2}),
];

class Sampler extends StatelessWidget {
  const Sampler({super.key});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Row(mainAxisSize: MainAxisSize.min, children: [
          PixelToilet(size: 28), SizedBox(width: 10),
          Text('GOTTA GO', style: TextStyle(fontFamily: pixelDisplay, fontSize: 13, color: Palette.gold)),
        ]),
        actions: [
          const Padding(padding: EdgeInsets.all(8), child: Center(child: PointsPill(points: 64))),
          Padding(padding: const EdgeInsets.all(6), child: AvatarView(avatar: ThroneConfig.basic.withThrone('seventies'), size: 36)),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Row(children: [
          for (final r in [4.6, 3.4, 1.8, null]) Padding(padding: const EdgeInsets.only(right: 10),
              child: PixelPin(color: ratingColor(r), size: 40)),
          const PixelPin(color: Color(0xFF5B6470), size: 40, blocked: true),
          const Spacer(), const StarRow(value: 3.5, size: 18),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (l, on) in const [('Free', true), ('Accessible', false), ('Changing table', false), ('Open 24h', true)])
            FilterChip(label: Text(l), selected: on, onSelected: (_) {}),
        ]),
        const SizedBox(height: 12),
        PixelBox(padding: EdgeInsets.zero, child: Column(children: [
          for (final b in sample) BathroomTile(bathroom: b, distanceMeters: 420, favorite: b.id == '1'),
        ])),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: () {}, icon: const Icon(Icons.directions), label: const Text('DIRECTIONS'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.rate_review_outlined), label: const Text('REVIEW'))),
        ]),
        const SizedBox(height: 16),
        PixelBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const PlayerTag(player: Player(id: 'x', username: 'TruckerTom', role: UserRole.trusted, points: 112,
              avatar: ThroneConfig(throne: 'victorian', throneColor: 'ivory', seat: 'wood', seatColor: 'oak',
                floor: 'checker', floorColor: 'white', floorAccent: 'noir', walls: 'damask', wallColor: 'forest',
                trimColor: 'walnut', wallArt: 'portrait')), showRank: true, trailing: '2d ago'),
          const SizedBox(height: 8),
          Text('Spotless and stocked. Ask for the key at the counter.', style: t.textTheme.bodyMedium),
          const SizedBox(height: 10),
          const RatingBarRow(label: 'Cleanliness', value: 4.5),
          const RatingBarRow(label: 'Safety', value: 3.0),
          const RatingBarRow(label: 'Supplies', value: 1.5),
        ])),
        const SizedBox(height: 16),
        const TextField(decoration: InputDecoration(labelText: 'Username')),
      ]),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () {}, icon: const Icon(Icons.add_location_alt_outlined), label: const Text('ADD BATHROOM')),
    );
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadFonts();
  });

  Future<void> shot(WidgetTester tester, String name, Size size, Widget w) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    await tester.runAsync(() => ThroneArt.load());
    await tester.pumpWidget(w);
    await settle(tester);
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$name.png'));
  }

  testWidgets('rooms', (tester) async {
    final looks = [ThroneConfig.basic, for (final t in thrones.keys.skip(1)) ThroneConfig.basic.withThrone(t)];
    await shot(tester, 'rooms', const Size(1240, 520), MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ColoredBox(color: const Color(0xFF24263D), child: Column(children: [
        Row(children: [for (final l in looks) SizedBox(width: 248, height: 232, child: ThroneView(config: l))]),
        const SizedBox(height: 12),
        Row(children: [
          for (final l in looks) Padding(padding: const EdgeInsets.all(6), child: AvatarView(avatar: l, size: 96)),
          for (final l in looks) Padding(padding: const EdgeInsets.all(6), child: AvatarView(avatar: l, size: 32)),
        ]),
      ])),
    ));
  });

  for (final (name, pal) in [('porcelain', Palette.porcelain), ('onyx', Palette.onyx)]) {
    testWidgets('builder $name', (tester) async {
      await shot(tester, 'builder_$name', const Size(412, 1500),
          app(pal, const ThroneBuilderScreen(), profile: me(60)));
    });
    testWidgets('builder wide $name', (tester) async {
      await shot(tester, 'builder_wide_$name', const Size(1240, 860),
          app(pal, const ThroneBuilderScreen(), profile: me(60)));
    });
    testWidgets('sampler $name', (tester) async {
      await shot(tester, 'sampler_$name', const Size(412, 1100), app(pal, const Sampler()));
    });
  }
}
