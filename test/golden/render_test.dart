import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gotta_go/avatar/shop.dart';
import 'package:gotta_go/avatar/throne.dart';
import 'package:gotta_go/avatar/throne_view.dart';
import 'package:gotta_go/models.dart';
import 'package:gotta_go/screens/throne_builder_screen.dart';
import 'package:gotta_go/state/app_state.dart';
import 'package:gotta_go/theme.dart';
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

const _base = 'https://abstrusegoose.github.io/Gotta-Go/shop/winter-2026/';

Future<void> loadExtras() async {
  final list = <ShopExtra>[];
  for (final (id, name, file, price, layer) in const [
    ('w26_lights', 'String Lights', 'lights', 30, 'back'),
    ('w26_snow', 'Snow Day', 'snow', 40, 'back'),
    ('w26_tree', 'Little Tree', 'tree', 60, 'back'),
    ('w26_gifts', 'Gift Pile', 'gifts', 50, 'front'),
  ]) {
    final bytes = File('web/shop/winter-2026/$file.png').readAsBytesSync();
    final codec = await ui.instantiateImageCodec(bytes);
    ExtraArt.preload('$_base$file.png', (await codec.getNextFrame()).image);
    list.add(ShopExtra(
      id: id, name: name, note: 'Winter treat', price: price, layer: layer, artUrl: '$_base$file.png',
      season: 'Winter 2026', from: DateTime.utc(2026, 12, 19), until: DateTime.utc(2027, 1, 7, 5),
    ));
  }
  ShopCatalog.extras.value = list;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadFonts();
  });

  for (final (name, pal) in [('porcelain', Palette.porcelain), ('onyx', Palette.onyx)]) {
    for (final tab in ['SEASONAL', 'THRONE']) {
      testWidgets('shop $tab $name', (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1;
        await tester.runAsync(() async {
          await ThroneArt.load();
          await loadExtras();
        });
        await tester.pumpWidget(AppScope(
          state: AppState.offline(
            profile: Profile(
              id: 'me', username: 'JimP', points: 120, balance: 45,
              avatar: ThroneConfig.basic.toggleExtra('w26_tree'),
            ),
            owned: {'extra:w26_tree', 'color:butter'},
          ),
          child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(pal),
              home: const ThroneBuilderScreen()),
        ));
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
          await tester.pump();
        }
        if (tab == 'SEASONAL') {
          await tester.tap(find.text('Gift Pile'));
          await tester.pump();
          await tester.tap(find.text('String Lights'));
          await tester.pump();
        } else {
          await tester.tap(find.text('THRONE').first);
          await tester.pump();
          await tester.tap(find.text("Starlight '57"));
          await tester.pump();
        }
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
          await tester.pump();
        }
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('shop_${tab.toLowerCase()}_$name.png'));
        if (tab == 'THRONE' && name == 'onyx') {
          await tester.tap(find.text('NEED 40').first);
          await tester.pump();
        }
      });
    }
  }

  testWidgets('checkout dialog', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    await tester.runAsync(() async {
      await ThroneArt.load();
      await loadExtras();
    });
    await tester.pumpWidget(AppScope(
      state: AppState.offline(
        profile: Profile(id: 'me', username: 'JimP', points: 300, balance: 200),
      ),
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(Palette.porcelain),
          home: const ThroneBuilderScreen()),
    ));
    await tester.pump();
    await tester.tap(find.text('Little Tree'));
    await tester.pump();
    await tester.tap(find.text('THRONE').first);
    await tester.pump();
    await tester.tap(find.text('Parlor Pull-Chain'));
    await tester.pump();
    await tester.tap(find.textContaining('BUY ·').first);
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump();
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shop_checkout.png'));
  });
}
