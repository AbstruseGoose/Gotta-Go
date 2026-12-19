import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadFonts();
  });

  for (final (name, pal) in [('porcelain', Palette.porcelain), ('onyx', Palette.onyx)]) {
    for (final (label, size) in [('phone', const Size(412, 915)), ('small', const Size(360, 740))]) {
      testWidgets('builder $label $name', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.runAsync(() => ThroneArt.load());
        await tester.pumpWidget(AppScope(
          state: AppState.offline(
            profile: Profile(id: 'me', username: 'JimP', points: 60,
                avatar: ThroneConfig.basic.withThrone('fifties')),
          ),
          child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(pal),
              home: const ThroneBuilderScreen()),
        ));
        for (var i = 0; i < 12; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
          await tester.pump();
        }
        if (label == 'small') {
          await tester.tap(find.text('FLOOR'));
          await tester.pump();
          await tester.drag(find.byType(ListView).last, const Offset(0, -200));
          await tester.pump();
        }
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('builder_${label}_$name.png'));
      });
    }
  }
}
