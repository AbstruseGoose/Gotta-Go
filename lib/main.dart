import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'avatar/shop.dart';
import 'config.dart';
import 'util/updates.dart';
import 'widgets/legal.dart';
import 'widgets/update_banner.dart';
import 'screens/admin_screen.dart';
import 'screens/delete_account_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/bathroom_screen.dart';
import 'screens/edit_bathroom_screen.dart';
import 'screens/home_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/reset_password_screen.dart';
import 'screens/review_screen.dart';
import 'screens/throne_builder_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';
import 'util/sfx.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseKey,
  );
  await themeController.load();
  await Sfx.load();
  unawaited(ShopCatalog.load()); // seasonal extras (no need to wait)
  unawaited(Updates.check()); // newer version? (Android only)
  // A password-reset link signs the person in with a recovery session:
  // send them straight to "choose a new password".
  Supabase.instance.client.auth.onAuthStateChange.listen((event) {
    if (event.event == AuthChangeEvent.passwordRecovery) {
      _router.go('/reset-password');
    }
  });
  runApp(GottaGoApp(state: AppState()));
}

final _router = GoRouter(
  // Auth links (email confirmation, password reset) arrive with tokens in the
  // URL; anything the router doesn't know goes to the home screen.
  errorBuilder: (_, _) => const HomeScreen(),
  routes: [
    GoRoute(path: '/reset-password', builder: (_, _) => const ResetPasswordScreen()),
    GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
    GoRoute(path: '/add', builder: (_, _) => const EditBathroomScreen()),
    GoRoute(path: '/signin', builder: (_, _) => const AuthScreen()),
    GoRoute(path: '/me', builder: (_, _) => const ProfileScreen()),
    GoRoute(path: '/admin', builder: (_, _) => const AdminScreen()),
    GoRoute(path: '/avatar', builder: (_, _) => const ThroneBuilderScreen()),
    GoRoute(path: '/delete-account', builder: (_, _) => const DeleteAccountScreen()),
    GoRoute(path: '/leaderboard', builder: (_, _) => const LeaderboardScreen()),
    GoRoute(
      path: '/b/:id',
      builder: (_, s) => BathroomScreen(id: s.pathParameters['id']!),
      routes: [
        GoRoute(
          path: 'edit',
          builder: (_, s) => EditBathroomScreen(id: s.pathParameters['id']!),
        ),
        GoRoute(
          path: 'review',
          builder: (_, s) => ReviewScreen(bathroomId: s.pathParameters['id']!),
        ),
      ],
    ),
  ],
);

final _porcelain = buildTheme(Palette.porcelain);
final _onyx = buildTheme(Palette.onyx);

class GottaGoApp extends StatelessWidget {
  const GottaGoApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeController,
        builder: (context, mode, _) => MaterialApp.router(
          title: 'GottaGo',
          debugShowCheckedModeBanner: false,
          theme: _porcelain,
          darkTheme: _onyx,
          themeMode: mode,
          routerConfig: _router,
          // flutter_map's built-in widgets still use the legacy Material library.
          builder: (context, child) => MaterialUiCompatibilityBridge(child: UpdateGate(child: TermsGate(child: child!))),
        ),
      ),
    );
  }
}
