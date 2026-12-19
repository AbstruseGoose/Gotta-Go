import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../data/repository.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../util/format.dart';
import '../widgets/common.dart';

/// Adds a new bathroom (when [id] is null) or edits an existing one.
class EditBathroomScreen extends StatefulWidget {
  const EditBathroomScreen({super.key, this.id});
  final String? id;

  @override
  State<EditBathroomScreen> createState() => _EditBathroomScreenState();
}

class _EditBathroomScreenState extends State<EditBathroomScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _address = TextEditingController();
  final _hours = TextEditingController();
  final _code = TextEditingController();
  final _map = MapController();

  bool get _isNew => widget.id == null;

  LatLng? _point;
  double? _accuracy;
  String _source = 'gps';
  PlaceType _type = PlaceType.business;
  AccessType _access = AccessType.public;
  bool _free = true;
  bool _open24 = false;
  final Set<Amenity> _amenities = {};
  List<Bathroom> _duplicates = [];

  bool _loading = true;
  bool _locating = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _isNew ? _locate() : _loadExisting());
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _address, _hours, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadExisting() async {
    try {
      final b = await Repository.bathroom(widget.id!);
      if (!mounted) return;
      if (b == null) {
        setState(() => _error = 'Bathroom not found.');
        return;
      }
      setState(() {
        _name.text = b.name;
        _description.text = b.description ?? '';
        _address.text = b.address ?? '';
        _hours.text = b.hours ?? '';
        _code.text = b.accessCode ?? '';
        _point = b.point;
        _source = b.locationSource;
        _type = b.placeType;
        _access = b.access;
        _free = b.isFree;
        _open24 = b.open24h;
        _amenities
          ..clear()
          ..addAll(b.amenities);
      });
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    final app = AppScope.read(context);
    final here = await app.locate(highAccuracy: true);
    if (!mounted) return;
    setState(() {
      _locating = false;
      _loading = false;
      if (here != null) {
        _point = here;
        _accuracy = app.locationAccuracy;
        _source = 'gps';
      } else {
        _error = app.locationError;
      }
    });
    if (here != null) {
      try {
        _map.move(here, 18);
      } catch (_) {
        // Map not built yet; it starts centred on the point anyway.
      }
      _checkDuplicates(here);
    }
  }

  Future<void> _checkDuplicates(LatLng p) async {
    if (!_isNew) return;
    try {
      final d = await Repository.possibleDuplicates(p.latitude, p.longitude);
      if (mounted) setState(() => _duplicates = d);
    } catch (_) {
      // Non-critical.
    }
  }

  void _placeManually(LatLng p) {
    final app = AppScope.read(context);
    if (!app.role.isTrusted) {
      showSnack(context,
          'Placing pins by hand unlocks after 10 contributions. For now we use your GPS.');
      return;
    }
    setState(() {
      _point = p;
      _source = 'manual';
      _accuracy = null;
    });
    _checkDuplicates(p);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_point == null) {
      showSnack(context, 'We need a location first.');
      return;
    }
    setState(() => _saving = true);
    final app = AppScope.read(context);
    final b = Bathroom(
      id: widget.id ?? '',
      name: _name.text.trim(),
      description: _description.text,
      address: _address.text,
      latitude: _point!.latitude,
      longitude: _point!.longitude,
      locationSource: _source,
      placeType: _type,
      access: _access,
      accessCode: _code.text,
      isFree: _free,
      open24h: _open24,
      hours: _hours.text,
      amenities: Set.of(_amenities),
    );
    try {
      if (_isNew) {
        final id = await Repository.addBathroom(b);
        await app.refreshUser(); // contribution count / trusted status
        if (mounted) context.pop(id);
      } else {
        await Repository.updateBathroom(widget.id!, b);
        if (mounted) context.pop(widget.id);
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final theme = Theme.of(context);
    final trusted = app.role.isTrusted;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Add a bathroom' : 'Edit bathroom'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: _saving || _point == null ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
          ),
        ],
      ),
      body: _loading && _point == null && _error == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(_isNew ? 'Getting your location…' : 'Loading…'),
                ],
              ),
            )
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
                children: [
                  _locationCard(theme, trusted),
                  if (_duplicates.isNotEmpty) _duplicatesCard(theme),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'Name *',
                      hintText: 'e.g. Pilot Travel Center, Exit 122',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().length < 2) ? 'Give it a name people will recognise' : null,
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<PlaceType>(
                    initialValue: _type,
                    decoration: const InputDecoration(labelText: 'Type of place', border: OutlineInputBorder()),
                    items: [
                      for (final t in PlaceType.values) DropdownMenuItem(value: t, child: Text(t.label)),
                    ],
                    onChanged: (v) => setState(() => _type = v ?? _type),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<AccessType>(
                    initialValue: _access,
                    decoration: const InputDecoration(labelText: 'How do you get in?', border: OutlineInputBorder()),
                    items: [
                      for (final a in AccessType.values) DropdownMenuItem(value: a, child: Text(a.label)),
                    ],
                    onChanged: (v) => setState(() => _access = v ?? _access),
                  ),
                  if (_access == AccessType.code) ...[
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _code,
                      maxLength: 40,
                      decoration: const InputDecoration(
                        labelText: 'Door code (if you know it)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Free to use'),
                    value: _free,
                    onChanged: (v) => setState(() => _free = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Open 24 hours'),
                    value: _open24,
                    onChanged: (v) => setState(() => _open24 = v),
                  ),
                  if (!_open24)
                    TextFormField(
                      controller: _hours,
                      maxLength: 200,
                      decoration: const InputDecoration(
                        labelText: 'Hours',
                        hintText: 'e.g. Mon–Sat 6am–10pm',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text('Amenities', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final a in Amenity.values)
                        FilterChip(
                          avatar: Icon(AmenityChips.iconFor(a), size: 16),
                          label: Text(a.label),
                          selected: _amenities.contains(a),
                          showCheckmark: false,
                          onSelected: (on) =>
                              setState(() => on ? _amenities.add(a) : _amenities.remove(a)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _description,
                    maxLength: 1000,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'How to find it',
                      hintText: 'e.g. Back left corner past the coolers',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _address,
                    maxLength: 200,
                    decoration: const InputDecoration(
                      labelText: 'Address (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _locationCard(ThemeData theme, bool trusted) {
    final p = _point;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (p != null)
            SizedBox(
              height: 220,
              child: FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: p,
                  initialZoom: 18,
                  maxZoom: 19,
                  onTap: (_, ll) => _placeManually(ll),
                  interactionOptions: InteractionOptions(
                    flags: trusted
                        ? InteractiveFlag.all & ~InteractiveFlag.rotate
                        : InteractiveFlag.pinchZoom | InteractiveFlag.doubleTapZoom,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate: AppConfig.tileUrl,
                    userAgentPackageName: AppConfig.packageName,
                    maxZoom: 19,
                  ),
                  if (_accuracy != null)
                    CircleLayer(circles: [
                      CircleMarker(
                        point: p,
                        radius: _accuracy!,
                        useRadiusInMeter: true,
                        color: theme.colorScheme.primary.withValues(alpha: 0.12),
                        borderColor: theme.colorScheme.primary.withValues(alpha: 0.5),
                        borderStrokeWidth: 1,
                      ),
                    ]),
                  MarkerLayer(markers: [
                    Marker(
                      point: p,
                      width: 44,
                      height: 44,
                      alignment: Alignment.topCenter,
                      child: Icon(Icons.location_on, size: 44, color: theme.colorScheme.primary),
                    ),
                  ]),
                ],
              ),
            ),
          ListTile(
            leading: Icon(_source == 'manual' ? Icons.touch_app_outlined : Icons.gps_fixed),
            title: Text(p == null
                ? (_error ?? 'No location yet')
                : _source == 'manual'
                    ? 'Pin placed by hand'
                    : 'Using your GPS${_accuracy != null ? ' (±${formatDistance(_accuracy!)})' : ''}'),
            subtitle: Text(trusted
                ? 'Tap the map to move the pin.'
                : 'Stand at the bathroom\'s entrance for the best pin.'),
            trailing: (_isNew || trusted)
                ? IconButton(
                    tooltip: 'Use my GPS',
                    onPressed: _locating ? null : _locate,
                    icon: _locating
                        ? const SizedBox(
                            width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.refresh),
                  )
                : null,
          ),
          if (_accuracy != null && _accuracy! > 75)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                'GPS is fuzzy right now. Step outside or wait a few seconds and tap refresh.',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }

  Widget _duplicatesCard(ThemeData theme) {
    return Card(
      color: theme.colorScheme.tertiaryContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ListTile(
            leading: Icon(Icons.copy_all_outlined),
            title: Text('Already listed?'),
            subtitle: Text('These are within about 130 ft. Review one instead of adding a duplicate.'),
          ),
          for (final d in _duplicates)
            ListTile(
              dense: true,
              title: Text(d.name),
              subtitle: Text(d.placeType.label),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => context.pushReplacement('/b/${d.id}'),
            ),
        ],
      ),
    );
  }
}
