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

  /// The web app (GitHub Pages).
  static const webUrl = String.fromEnvironment(
    'WEB_URL',
    defaultValue: 'https://abstrusegoose.github.io/Gotta-Go/',
  );

  /// Where a sign-up confirmation email lands: a "you're confirmed" page.
  /// Add it under Supabase → Authentication → URL Configuration → Redirect URLs.
  static const confirmUrl = String.fromEnvironment(
    'CONFIRM_URL',
    defaultValue: 'https://abstrusegoose.github.io/Gotta-Go/confirmed.html',
  );

  /// Where a password-reset email lands: the web app, which opens the
  /// "choose a new password" screen.
  static const resetUrl = String.fromEnvironment(
    'RESET_URL',
    defaultValue: 'https://abstrusegoose.github.io/Gotta-Go/',
  );

  static const apkUrl = 'https://github.com/AbstruseGoose/Gotta-Go/releases/latest/download/GottaGo.apk';

  /// Where this build is distributed: 'apk' (sideloaded, the default) or
  /// 'play' (Google Play). Play builds: --dart-define=STORE=play. They never
  /// point people at the APK; updates go through the Play Store.
  static const store = String.fromEnvironment('STORE', defaultValue: 'apk');
  static bool get playStore => store == 'play';

  /// Newest release (tag + notes), read to tell people an update exists.
  static const latestReleaseApi = 'https://api.github.com/repos/AbstruseGoose/Gotta-Go/releases/latest';
  static const releasesPage = 'https://github.com/AbstruseGoose/Gotta-Go/releases/latest';
  static const playStoreUrl = 'https://play.google.com/store/apps/details?id=$packageName';

  // Legal pages (served with the website from web/).
  static const termsVersion = 1;
  static const supportEmail = 'support@abstrusenetworks.com';
  static const privacyUrl = 'https://abstrusegoose.github.io/Gotta-Go/privacy.html';
  static const termsUrl = 'https://abstrusegoose.github.io/Gotta-Go/terms.html';
  static const deleteAccountUrl = 'https://abstrusegoose.github.io/Gotta-Go/delete-account.html';

  static const photoBucket = 'bathroom-photos';
  static const packageName = 'com.abstrusenetworks.gotta_go';
}
