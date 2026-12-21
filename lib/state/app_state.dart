import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../data/repository.dart';
import '../models.dart';

/// App-wide state: who's signed in, their role, their favorites and where
/// the device is.
class AppState extends ChangeNotifier {
  AppState() {
    _authSub = db.auth.onAuthStateChange.listen((event) {
      if (event.event == AuthChangeEvent.signedIn ||
          event.event == AuthChangeEvent.signedOut ||
          event.event == AuthChangeEvent.userUpdated ||
          event.event == AuthChangeEvent.initialSession) {
        refreshUser();
      }
    });
  }

  /// No Supabase connection (tests and screenshots).
  AppState.offline({this.profile, Set<String>? owned}) {
    if (owned != null) this.owned = owned;
  }

  StreamSubscription<AuthState>? _authSub;

  Profile? profile;
  Set<String> favorites = {};

  /// Shop items the player owns ('slot:id').
  Set<String> owned = {};

  /// Players this player has blocked: their posts are hidden.
  Set<String> blocked = {};

  bool isBlocked(String? userId) => userId != null && blocked.contains(userId);

  Future<void> block(String userId) async {
    await Repository.block(userId);
    blocked = {...blocked, userId};
    notifyListeners();
  }

  Future<void> unblock(String userId) async {
    await Repository.unblock(userId);
    blocked = {...blocked}..remove(userId);
    notifyListeners();
  }

  /// Signed in but hasn't accepted the current Terms of Use.
  bool get needsTerms => profile != null && profile!.termsVersion < AppConfig.termsVersion;

  Future<void> acceptTerms() async {
    await Repository.acceptTerms(AppConfig.termsVersion);
    await refreshUser();
  }

  LatLng? location;
  double? locationAccuracy;
  String? locationError;
  bool locating = false;

  User? get user {
    if (_authSub == null) return null;
    return db.auth.currentUser;
  }

  bool get signedIn => user != null || (_authSub == null && profile != null);
  UserRole get role => profile?.role ?? UserRole.user;

  Future<void> refreshUser() async {
    if (_authSub == null) return;
    if (!signedIn) {
      profile = null;
      favorites = {};
      owned = {};
      blocked = {};
      notifyListeners();
      return;
    }
    try {
      profile = await Repository.myProfile();
      favorites = await Repository.favoriteIds();
      owned = await Repository.myItems();
      blocked = await Repository.blockedIds();
    } catch (e) {
      debugPrint('refreshUser failed: $e');
    }
    notifyListeners();
    _watchPool();
  }

  // ------------------------------------------------- moderation pool badge

  /// Items waiting in the moderators' pool (staff only), kept live.
  int poolWaiting = 0;
  RealtimeChannel? _poolChannel;
  Timer? _poolDebounce;

  Future<void> refreshPool() async {
    if (!role.isStaff) return;
    try {
      final items = await Repository.modQueue();
      poolWaiting = items.where((i) => i.available).length;
      notifyListeners();
    } catch (e) {
      debugPrint('pool count failed: $e');
    }
  }

  void _watchPool() {
    if (!role.isStaff) {
      _unwatchPool();
      poolWaiting = 0;
      return;
    }
    refreshPool();
    if (_poolChannel != null) return;
    try {
      _poolChannel = Repository.watchModQueue(() {
        _poolDebounce?.cancel();
        _poolDebounce = Timer(const Duration(milliseconds: 600), refreshPool);
      });
    } catch (e) {
      debugPrint('pool watch failed: $e');
    }
  }

  void _unwatchPool() {
    final c = _poolChannel;
    _poolChannel = null;
    if (c != null) Repository.unwatch(c);
  }

  Player? get me => profile?.asPlayer;

  /// Admins own every shop item (the database agrees: owns_item).
  bool get ownsEverything => role.isAdmin;

  bool ownsItem(String key) => ownsEverything || owned.contains(key);

  /// Buys [items] ('slot:id'), then reloads the wallet and what's owned.
  Future<void> buy(List<String> items) async {
    await Repository.buyItems(items);
    await refreshUser();
  }

  Future<void> toggleFavorite(String bathroomId) async {
    final makeFav = !favorites.contains(bathroomId);
    // Optimistic update.
    makeFav ? favorites.add(bathroomId) : favorites.remove(bathroomId);
    notifyListeners();
    try {
      await Repository.setFavorite(bathroomId, makeFav);
    } catch (e) {
      makeFav ? favorites.remove(bathroomId) : favorites.add(bathroomId);
      notifyListeners();
      rethrow;
    }
  }

  /// Gets a fresh GPS fix. Returns null (and sets [locationError]) if
  /// location is off or denied.
  Future<LatLng?> locate({bool highAccuracy = false}) async {
    locating = true;
    locationError = null;
    notifyListeners();
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        locationError = 'Location is turned off on this device.';
        return null;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        locationError = 'Location permission was denied.';
        return null;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: highAccuracy ? LocationAccuracy.best : LocationAccuracy.high,
          timeLimit: const Duration(seconds: 20),
        ),
      );
      location = LatLng(pos.latitude, pos.longitude);
      locationAccuracy = pos.accuracy;
      return location;
    } catch (e) {
      locationError = 'Couldn\'t get your location.';
      debugPrint('locate failed: $e');
      return null;
    } finally {
      locating = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await db.auth.signOut();
  }

  @override
  void dispose() {
    _poolDebounce?.cancel();
    _unwatchPool();
    _authSub?.cancel();
    super.dispose();
  }
}

/// Makes [AppState] available to the widget tree without extra packages.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
