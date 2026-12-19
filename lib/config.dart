/// Build-time configuration.
///
/// Override any value without editing code:
///   flutter build apk --dart-define=SUPABASE_URL=https://xyz.supabase.co \
///                     --dart-define=SUPABASE_KEY=<anon or publishable key>
///
/// The Supabase publishable key is designed to ship inside client apps;
/// Row Level Security in the database is what protects the data.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ugkgtknsenqeqvpdcugy.supabase.co',
  );

  static const supabaseKey = String.fromEnvironment(
    'SUPABASE_KEY',
    defaultValue: 'sb_publishable_rBFIuvbcHbMQo7otn6ieWw_oWCIQJlU',
  );

  /// Map tiles. Defaults to OpenStreetMap's public tiles, which are fine for a
  /// beta; switch to a paid provider (MapTiler, Stadia, Mapbox) before launch.
  static const tileUrl = String.fromEnvironment(
    'TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  static const tileAttribution = String.fromEnvironment(
    'TILE_ATTRIBUTION',
    defaultValue: '© OpenStreetMap contributors',
  );

  /// Where a sign-up confirmation or password-reset email sends people back to.
  static const authRedirectUrl = String.fromEnvironment('AUTH_REDIRECT_URL');

  static const photoBucket = 'bathroom-photos';
  static const packageName = 'com.abstrusenetworks.gotta_go';
}
