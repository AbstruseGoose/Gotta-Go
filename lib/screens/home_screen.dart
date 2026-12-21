import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/repository.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import '../widgets/update_banner.dart';
import '../theme.dart';
import '../widgets/pixel.dart';
import '../widgets/player.dart';

enum SortBy {
  distance('Closest'),
  overall('Best overall'),
  cleanliness('Cleanest'),
  smell('Best smell'),
  safety('Safest'),
  supplies('Best stocked'),
  accessibility('Most accessible'),
  crowding('Least crowded'),
  reviews('Most reviewed');

  const SortBy(this.label);
  final String label;
}

enum QuickFilter {
  free('Free', Icons.money_off),
  accessible('Accessible', Icons.accessible),
  changing('Changing table', Icons.baby_changing_station),
  neutral('Gender neutral', Icons.transgender),
  open24('Open 24h', Icons.schedule),
  topRated('4★ & up', Icons.star_rounded);

  const QuickFilter(this.label, this.icon);
  final String label;
  final IconData icon;

  bool test(Bathroom b) => switch (this) {
        QuickFilter.free => b.isFree,
        QuickFilter.accessible => b.has(Amenity.wheelchair_accessible),
        QuickFilter.changing => b.has(Amenity.changing_table),
        QuickFilter.neutral => b.has(Amenity.gender_neutral),
        QuickFilter.open24 => b.open24h,
        QuickFilter.topRated => (b.overall ?? 0) >= 4,
      };
}

/// Anderson County, TN — where the first bathrooms get posted.
const _fallbackCenter = LatLng(36.1034, -84.1319);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _map = MapController();
  final _sheet = DraggableScrollableController();
  Timer? _debounce;

  List<Bathroom> _bathrooms = [];
  bool _loading = false;
  String? _error;
  bool _mapReady = false;
  SortBy _sort = SortBy.distance;
  final Set<QuickFilter> _filters = {};
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _goToMe(initial: true));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _sheet.dispose();
    super.dispose();
  }

  LatLng get _reference =>
      AppScope.read(context).location ?? (_mapReady ? _map.camera.center : _fallbackCenter);

  Future<void> _goToMe({bool initial = false}) async {
    final app = AppScope.read(context);
    final here = await app.locate();
    if (!mounted) return;
    if (here != null && _mapReady) {
      _map.move(here, 15);
    } else if (here == null && !initial && app.locationError != null) {
      showSnack(context, app.locationError!);
    }
    _scheduleLoad(immediate: true);
  }

  void _scheduleLoad({bool immediate = false}) {
    _debounce?.cancel();
    _debounce = Timer(Duration(milliseconds: immediate ? 0 : 450), _load);
  }

  Future<void> _load() async {
    if (!_mapReady) return;
    final bounds = _map.camera.visibleBounds;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await Repository.bathroomsInView(
        south: bounds.south,
        west: bounds.west,
        north: bounds.north,
        east: bounds.east,
      );
      if (!mounted) return;
      setState(() => _bathrooms = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Bathroom> get _visible {
    final ref = _reference;
    final list = _bathrooms.where((b) => _filters.every((f) => f.test(b))).toList();
    double avg(Bathroom b, RatingCategory c) => b.averages[c] ?? -1;
    switch (_sort) {
      case SortBy.distance:
        list.sort((a, b) => metersBetween(ref, a.point).compareTo(metersBetween(ref, b.point)));
      case SortBy.reviews:
        list.sort((a, b) => b.reviewCount.compareTo(a.reviewCount));
      default:
        final cat = RatingCategory.values.byName(_sort.name);
        list.sort((a, b) => avg(b, cat).compareTo(avg(a, cat)));
    }
    return list;
  }

  Future<void> _open(Bathroom b) async {
    await context.push('/b/${b.id}');
    if (mounted) _scheduleLoad(immediate: true);
  }

  Future<void> _add() async {
    final app = AppScope.read(context);
    if (!app.signedIn) {
      final ok = await context.push<bool>('/signin');
      if (ok != true || !mounted) return;
    }
    final newId = await context.push<String>('/add');
    if (newId != null && mounted) {
      showSnack(context, 'Bathroom added! Your points unlock when someone else rates it.');
      _scheduleLoad(immediate: true);
      context.push('/b/$newId');
    }
  }

  void _select(Bathroom b) {
    setState(() => _selectedId = b.id);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final app = AppScope.of(context);
    final visible = _visible;

    final map = _buildMap(visible, app);
    final list = _buildList(visible, app, scrollController: null);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelToilet(size: 28),
            SizedBox(width: 10),
            Text('GOTTA GO', style: TextStyle(fontFamily: pixelDisplay, fontSize: 13, color: Palette.gold)),
          ],
        ),
        actions: [
          if (app.role.isStaff)
            IconButton(
              tooltip: 'Moderation',
              icon: Badge(
                isLabelVisible: app.poolWaiting > 0,
                label: Text('${app.poolWaiting}'),
                child: const Icon(Icons.shield_outlined),
              ),
              onPressed: () => context.push('/admin'),
            ),
          IconButton(
            tooltip: Theme.of(context).brightness == Brightness.dark ? 'Porcelain mode' : 'Onyx mode',
            icon: Icon(Theme.of(context).brightness == Brightness.dark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined),
            onPressed: () => themeController.set(
                Theme.of(context).brightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark),
          ),
          IconButton(
            tooltip: 'Leaderboard',
            icon: const Icon(Icons.emoji_events_outlined),
            onPressed: () => context.push('/leaderboard'),
          ),
          if (app.signedIn && app.profile != null) ...[
            PointsPill(points: app.profile!.balance, onTap: () => context.push('/avatar')),
            IconButton(
              tooltip: 'My account',
              icon: AvatarView(avatar: app.profile!.avatar, size: 36),
              onPressed: () => context.push('/me'),
            ),
          ] else
            IconButton(
              tooltip: 'Sign in',
              icon: const Icon(Icons.login),
              onPressed: () => context.push('/signin'),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add bathroom'),
      ),
      body: Column(
        children: [
          const UpdateBanner(),
          Expanded(
            child: wide
          ? Row(
              children: [
                Container(
                  width: 420,
                  decoration: BoxDecoration(
                    color: Palette.of(context).surface,
                    border: Border(right: BorderSide(color: Palette.of(context).border, width: 3)),
                  ),
                  child: list,
                ),
                Expanded(child: map),
              ],
            )
          : Stack(
              children: [
                Positioned.fill(child: map),
                DraggableScrollableSheet(
                  controller: _sheet,
                  initialChildSize: 0.32,
                  minChildSize: 0.12,
                  maxChildSize: 0.92,
                  snap: true,
                  snapSizes: const [0.12, 0.32, 0.92],
                  builder: (context, scroll) => Container(
                    decoration: BoxDecoration(
                      color: Palette.of(context).surface,
                      border: Border(top: BorderSide(color: Palette.of(context).border, width: 3)),
                    ),
                    child: _buildList(visible, app, scrollController: scroll),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMap(List<Bathroom> visible, AppState app) {
    final scheme = Theme.of(context).colorScheme;
    final selected = visible.where((b) => b.id == _selectedId).firstOrNull;
    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: app.location ?? _fallbackCenter,
            initialZoom: app.location != null ? 15 : 12,
            minZoom: 3,
            maxZoom: 19,
            onMapReady: () {
              _mapReady = true;
              _scheduleLoad(immediate: true);
            },
            onPositionChanged: (camera, hasGesture) => _scheduleLoad(),
            onTap: (_, _) => setState(() => _selectedId = null),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: AppConfig.tileUrl,
              userAgentPackageName: AppConfig.packageName,
              maxZoom: 19,
            ),
            if (app.location != null)
              MarkerLayer(markers: [
                Marker(
                  point: app.location!,
                  width: 22,
                  height: 22,
                  child: Container(
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [BoxShadow(blurRadius: 6, color: Color(0x55000000))],
                    ),
                  ),
                ),
              ]),
            MarkerLayer(
              markers: [
                for (final b in visible)
                  Marker(
                    point: b.point,
                    width: b.id == _selectedId ? 46 : 36,
                    height: b.id == _selectedId ? 46 : 36,
                    alignment: Alignment.topCenter,
                    child: GestureDetector(
                      onTap: () => _select(b),
                      child: BathroomPin(bathroom: b, selected: b.id == _selectedId),
                    ),
                  ),
              ],
            ),
          ],
        ),
        // Attribution (required by OpenStreetMap's tile policy).
        Positioned(
          left: 8,
          bottom: 8,
          child: GestureDetector(
            onTap: () => launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              color: const Color(0xCCFFFFFF),
              child: const Text(AppConfig.tileAttribution,
                  style: TextStyle(fontSize: 11, color: Color(0xFF333333))),
            ),
          ),
        ),
        Positioned(
          right: 12,
          top: 12,
          child: FloatingActionButton.small(
            heroTag: 'locate',
            tooltip: 'Go to my location',
            onPressed: app.locating ? null : _goToMe,
            child: app.locating
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.my_location),
          ),
        ),
        if (_loading)
          const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator()),
        if (selected != null)
          Positioned(
            left: 12,
            right: 64,
            top: 12,
            child: PixelBox(
              padding: EdgeInsets.zero,
              child: BathroomTile(
                bathroom: selected,
                distanceMeters: metersBetween(_reference, selected.point),
                favorite: app.favorites.contains(selected.id),
                onTap: () => _open(selected),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildList(List<Bathroom> visible, AppState app, {ScrollController? scrollController}) {
    final theme = Theme.of(context);
    final ref = _reference;
    final header = <Widget>[
      if (scrollController != null)
        Center(
          child: Container(
            margin: const EdgeInsets.only(top: 8, bottom: 4),
            width: 40,
            height: 6,
            decoration: BoxDecoration(color: theme.colorScheme.outline),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _loading && _bathrooms.isEmpty
                    ? 'Looking around…'
                    : '${visible.length} bathroom${visible.length == 1 ? '' : 's'} in view',
                style: theme.textTheme.titleMedium,
              ),
            ),
            DropdownButton<SortBy>(
              dropdownColor: theme.colorScheme.surface,
              value: _sort,
              underline: const SizedBox.shrink(),
              icon: const Icon(Icons.sort),
              items: [
                for (final s in SortBy.values) DropdownMenuItem(value: s, child: Text(s.label)),
              ],
              onChanged: (s) => setState(() => _sort = s ?? _sort),
            ),
          ],
        ),
      ),
      SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          children: [
            for (final f in QuickFilter.values)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  avatar: Icon(f.icon, size: 16),
                  label: Text(f.label),
                  selected: _filters.contains(f),
                  showCheckmark: false,
                  onSelected: (on) =>
                      setState(() => on ? _filters.add(f) : _filters.remove(f)),
                ),
              ),
          ],
        ),
      ),
      if (_error != null)
        ListTile(
          leading: Icon(Icons.cloud_off, color: theme.colorScheme.error),
          title: Text(_error!),
          trailing: TextButton(onPressed: _load, child: const Text('Retry')),
        ),
      const Divider(height: 1),
    ];

    final empty = !_loading && _error == null && visible.isEmpty;

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: header.length + (empty ? 1 : visible.length),
      itemBuilder: (context, i) {
        if (i < header.length) return header[i];
        if (empty) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const PixelToilet(size: 56),
                const SizedBox(height: 8),
                Text(
                  _bathrooms.isEmpty
                      ? 'No bathrooms posted here yet.\nBe the first — tap “Add bathroom”.'
                      : 'Nothing matches those filters. Try zooming out.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }
        final b = visible[i - header.length];
        return BathroomTile(
          bathroom: b,
          distanceMeters: metersBetween(ref, b.point),
          favorite: app.favorites.contains(b.id),
          onTap: () {
            if (_mapReady) _map.move(b.point, _map.camera.zoom < 15 ? 16 : _map.camera.zoom);
            _select(b);
            _open(b);
          },
        );
      },
    );
  }
}
