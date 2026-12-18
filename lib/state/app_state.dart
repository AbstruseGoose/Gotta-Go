import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  late final StreamSubscription<AuthState> _authSub;

  Profile? profile;
  Set<String> favorites = {};
  Set<String> unlocks = {};
  List<AvatarItem> catalog = [];
  LatLng? location;
  double? locationAccuracy;
  String? locationError;
  bool locating = false;

  User? get user => db.auth.currentUser;
  bool get signedIn => user != null;
  UserRole get role => profile?.role ?? UserRole.user;

  Future<void> refreshUser() async {
    if (!signedIn) {
      profile = null;
      favorites = {};
      unlocks = {};
      notifyListeners();
      return;
    }
    try {
      profile = await Repository.myProfile();
      favorites = await Repository.favoriteIds();
      unlocks = await Repository.myUnlocks();
    } catch (e) {
      debugPrint('refreshUser failed: $e');
    }
    notifyListeners();
  }

  Player? get me => profile?.asPlayer;

  Future<List<AvatarItem>> loadCatalog({bool force = false}) async {
    if (catalog.isEmpty || force) {
      catalog = await Repository.avatarCatalog();
      notifyListeners();
    }
    return catalog;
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
    _authSub.cancel();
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
