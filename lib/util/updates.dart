/// "There's a newer version" for the Android app.
///
/// Only tells people and links them to it: the app never downloads or
/// installs anything itself (Google Play forbids apps updating themselves).
/// Sideloaded builds link to the newest APK; Play Store builds
/// (--dart-define=STORE=play) link to the Play Store listing.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/repository.dart';

class UpdateInfo {
  const UpdateInfo({
    required this.current,
    required this.latest,
    this.notes = '',
    this.message = '',
    this.required = false,
  });

  final String current;
  final String latest;
  final String notes;

  /// Extra line set by an admin in app_config.
  final String message;

  /// This version is below the minimum: it has to update.
  final bool required;
}

/// -1, 0 or 1. "v0.1.10" > "0.1.9"; anything unparseable counts as 0.
int compareVersions(String a, String b) {
  List<int> parts(String v) => v
      .replaceFirst(RegExp(r'^[vV]'), '')
      .split(RegExp(r'[+\-]'))
      .first
      .split('.')
      .map((p) => int.tryParse(p) ?? 0)
      .toList();
  final x = parts(a), y = parts(b);
  for (var i = 0; i < 3; i++) {
    final d = (i < x.length ? x[i] : 0).compareTo(i < y.length ? y[i] : 0);
    if (d != 0) return d.sign;
  }
  return 0;
}

/// Release notes trimmed for a dialog: no headings or links clutter.
String tidyNotes(String body) {
  final lines = body
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty && !l.startsWith('#') && !l.startsWith('**Full Changelog'))
      .map((l) => l
          .replaceAll(RegExp(r'\s+by @\S+ in \S+$'), '')
          .replaceAll(RegExp(r'\s+in https://\S+$'), ''))
      .take(12)
      .join('\n');
  return lines.length > 700 ? '${lines.substring(0, 700)}…' : lines;
}

class Updates {
  static final available = ValueNotifier<UpdateInfo?>(null);
  static String? currentVersion;
  static const _dismissKey = 'update_dismissed';

  /// Where the update button goes.
  static String get updateUrl => AppConfig.playStore ? AppConfig.playStoreUrl : AppConfig.apkUrl;

  static Future<void> open() => launchUrl(Uri.parse(updateUrl), mode: LaunchMode.externalApplication);

  static Future<void> openReleaseNotes() =>
      launchUrl(Uri.parse(AppConfig.releasesPage), mode: LaunchMode.externalApplication);

  /// Checks once at start (and from "Check for updates"). [manual] ignores
  /// "Later" and returns what it found.
  static Future<UpdateInfo?> check({bool manual = false}) async {
    // The website is always the newest version; this is for installed apps.
    if (kIsWeb) return null;
    try {
      currentVersion ??= (await PackageInfo.fromPlatform()).version;
      final current = currentVersion!;

      var minVersion = '';
      var message = '';
      try {
        final rows = await db.from('app_config').select('key, value');
        for (final r in rows) {
          if (r['key'] == 'min_android_version') minVersion = (r['value'] as String?)?.trim() ?? '';
          if (r['key'] == 'update_message') message = (r['value'] as String?)?.trim() ?? '';
        }
      } catch (_) {}

      // Play builds learn about updates from the Play Store itself; they only
      // need the minimum-version check.
      var latest = current;
      var notes = '';
      if (!AppConfig.playStore) {
        final res = await http
            .get(Uri.parse(AppConfig.latestReleaseApi), headers: {'Accept': 'application/vnd.github+json'})
            .timeout(const Duration(seconds: 10));
        if (res.statusCode == 200) {
          final j = jsonDecode(res.body) as Map<String, dynamic>;
          latest = ((j['tag_name'] as String?) ?? current).replaceFirst(RegExp(r'^[vV]'), '');
          notes = tidyNotes((j['body'] as String?) ?? '');
        }
      }

      final required = minVersion.isNotEmpty && compareVersions(current, minVersion) < 0;
      if (required && compareVersions(latest, minVersion) < 0) latest = minVersion;
      final newer = compareVersions(latest, current) > 0;
      if (!newer && !required) {
        available.value = null;
        return null;
      }
      final info = UpdateInfo(current: current, latest: latest, notes: notes, message: message, required: required);
      if (!manual && !required) {
        final prefs = await SharedPreferences.getInstance();
        if (prefs.getString(_dismissKey) == latest) return info; // "Later" for this version
      }
      available.value = info;
      return info;
    } catch (e) {
      debugPrint('update check failed: $e');
      return null;
    }
  }

  /// "Later": hide the banner until an even newer version comes out.
  static Future<void> dismiss() async {
    final info = available.value;
    if (info == null || info.required) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dismissKey, info.latest);
    available.value = null;
  }
}
