/// Build-time configuration.
///
/// Override any value without editing code:
///   flutter build apk --dart-define=SUPABASE_URL=https://xyz.supabase.co \
///                     --dart-define=SUPABASE_KEY=<anon or publishable key>
///
/// The Supabase anon/publishable key is designed to ship inside client apps;
/// Row Level Security in the database is what protects the data.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://pmyvqzvfgfhuagfdinhc.supabase.co',
  );

  static const supabaseKey = String.fromEnvironment(
    'SUPABASE_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InBteXZxenZmZ2ZodWFnZmRpbmhjIiwicm9sZSI6ImFub24iLCJpYXQiOjE3MzY4NzA3ODMsImV4cCI6MjA1MjQ0Njc4M30.9w-UiAq7y4v8lN0rUq2rz5lJoZ-ZTmH_xYCz3eqiLAU',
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
