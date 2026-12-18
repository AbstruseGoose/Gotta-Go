import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/admin_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/avatar_screen.dart';
import 'screens/bathroom_screen.dart';
import 'screens/edit_bathroom_screen.dart';
import 'screens/home_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/review_screen.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseKey,
  );
  runApp(GottaGoApp(state: AppState()));
}

final _router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
    GoRoute(path: '/add', builder: (_, _) => const EditBathroomScreen()),
    GoRoute(path: '/signin', builder: (_, _) => const AuthScreen()),
    GoRoute(path: '/me', builder: (_, _) => const ProfileScreen()),
    GoRoute(path: '/admin', builder: (_, _) => const AdminScreen()),
    GoRoute(path: '/avatar', builder: (_, _) => const AvatarScreen()),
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

const _seed = Color(0xFF0E7C86); // teal
const _star = Color(0xFFF2A900); // amber

ThemeData _theme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: _seed,
    brightness: brightness,
    tertiary: _star,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      centerTitle: false,
    ),
    chipTheme: const ChipThemeData(shape: StadiumBorder()),
  );
}

class GottaGoApp extends StatelessWidget {
  const GottaGoApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp.router(
        title: 'GottaGo',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        routerConfig: _router,
        // flutter_map's built-in widgets still use the legacy Material library.
        builder: (context, child) => MaterialUiCompatibilityBridge(child: child!),
      ),
    );
  }
}
