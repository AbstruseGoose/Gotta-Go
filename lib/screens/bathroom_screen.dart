import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../data/repository.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/photo_meta.dart';
import '../widgets/common.dart';
import '../widgets/photo_gallery.dart';
import '../widgets/player.dart';
import '../widgets/stall_wall.dart';

class BathroomScreen extends StatefulWidget {
  const BathroomScreen({super.key, required this.id});
  final String id;

  @override
  State<BathroomScreen> createState() => _BathroomScreenState();
}

class _BathroomScreenState extends State<BathroomScreen> {
  Bathroom? _b;
  List<Review> _reviews = [];
  List<Photo> _photos = [];
  bool _loading = true;
  String? _error;
  bool _uploading = false;
  int _uploadDone = 0;
  int _uploadTotal = 0;

  /// Most photos picked from the gallery at once.
  static const _maxPhotos = 10;
  Set<String> _helpful = {};
  Visits _visits = const Visits();
  List<StallNote> _notes = [];
  bool _checkingIn = false;
  bool _writing = false;
  int _ink = 0;
  final _noteText = TextEditingController();

  @override
  void dispose() {
    _noteText.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        Repository.bathroom(widget.id),
        Repository.reviews(widget.id),
        Repository.photos(widget.id),
      ]);
      if (!mounted) return;
      setState(() {
        _b = results[0] as Bathroom?;
        _reviews = _unblocked(results[1] as List<Review>, (r) => r.userId);
        _photos = _unblocked(results[2] as List<Photo>, (p) => p.userId);
        if (_b == null) _error = 'This bathroom isn\'t available.';
      });
      final votes = await Repository.myHelpfulVotes(_reviews.map((r) => r.id));
      if (mounted) setState(() => _helpful = votes);
      _loadSocial();
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Hides posts from players you've blocked.
  List<T> _unblocked<T>(List<T> items, String Function(T) author) {
    final app = AppScope.read(context);
    return items.where((i) => !app.isBlocked(author(i))).toList();
  }

  Future<void> _block(Player? who) async {
    if (who == null) return;
    if (!await _requireSignIn() || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Block ${who.username}?'),
        content: const Text("You won't see their reviews, photos or notes anymore. "
            "They aren't told. You can unblock them from your account page."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Block')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await AppScope.read(context).block(who.id);
      if (!mounted) return;
      showSnack(context, '${who.username} is blocked.');
      _load();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  /// Visit tally and stall notes (load after the page so it shows fast).
  Future<void> _loadSocial() async {
    try {
      final r = await Future.wait([Repository.visits(widget.id), Repository.stallNotes(widget.id)]);
      if (!mounted) return;
      setState(() {
        _visits = r[0] as Visits;
        _notes = _unblocked(r[1] as List<StallNote>, (n) => n.userId);
      });
    } catch (e) {
      debugPrint('social load failed: $e');
    }
  }

  Future<void> _checkIn() async {
    if (!await _requireSignIn() || !mounted) return;
    final app = AppScope.read(context);
    setState(() => _checkingIn = true);
    try {
      final here = app.role.isStaff ? app.location : await app.locate(highAccuracy: true);
      await Repository.checkIn(widget.id, lat: here?.latitude, lng: here?.longitude);
      if (!mounted) return;
      showSnack(context, "Checked in. Thanks for visiting!");
      _loadSocial();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _checkingIn = false);
    }
  }

  Future<void> _write() async {
    final text = _noteText.text.trim();
    if (text.isEmpty) return;
    if (!await _requireSignIn() || !mounted) return;
    setState(() => _writing = true);
    try {
      await Repository.writeOnStall(widget.id, text, _ink);
      _noteText.clear();
      if (mounted) FocusScope.of(context).unfocus();
      await _loadSocial();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _noteMenu(StallNote n) async {
    final app = AppScope.read(context);
    final mine = n.userId == app.user?.id;
    final staff = app.role.isStaff;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!mine)
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Report this note'),
              onTap: () => Navigator.pop(context, 'report'),
            ),
          if (!mine && n.author != null)
            ListTile(
              leading: const Icon(Icons.block),
              title: Text('Block ${n.author!.username}'),
              onTap: () => Navigator.pop(context, 'block'),
            ),
          if (staff)
            ListTile(
              leading: Icon(n.isHidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              title: Text(n.isHidden ? 'Unhide' : 'Hide'),
              onTap: () => Navigator.pop(context, 'hide'),
            ),
          if (mine || staff)
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Scrub it off (delete)'),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
        ]),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'report':
        if (!await _requireSignIn() || !mounted) return;
        final sent = await showReportDialog(context, stallNoteId: n.id);
        if (sent && mounted) showSnack(context, 'Thanks — a moderator will take a look.');
      case 'block':
        await _block(n.author);
      case 'hide':
        await _socialAction(() => Repository.setStallNoteHidden(n.id, !n.isHidden), n.isHidden ? 'Unhidden' : 'Hidden');
      case 'delete':
        await _socialAction(() => Repository.deleteStallNote(n.id), 'Scrubbed off');
    }
  }

  Future<void> _socialAction(Future<void> Function() action, String done) async {
    try {
      await action();
      if (mounted) showSnack(context, done);
      await _loadSocial();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  /// Sends the user to sign in first if needed. Returns true when signed in.
  Future<bool> _requireSignIn() async {
    if (AppScope.read(context).signedIn) return true;
    final ok = await context.push<bool>('/signin');
    return ok == true;
  }

  Future<void> _review() async {
    if (!await _requireSignIn() || !mounted) return;
    final saved = await context.push<bool>('/b/${widget.id}/review');
    if (saved == true) _load();
  }

  Future<void> _edit() async {
    final saved = await context.push<String>('/b/${widget.id}/edit');
    if (saved != null) _load();
  }

  Future<void> _favorite() async {
    if (!await _requireSignIn() || !mounted) return;
    try {
      await AppScope.read(context).toggleFavorite(widget.id);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  Future<void> _addPhoto() async {
    if (!await _requireSignIn() || !mounted) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              subtitle: const Text('Pick up to 10 at once'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picker = ImagePicker();
    final files = source == ImageSource.gallery
        ? await picker.pickMultiImage(maxWidth: 1600, maxHeight: 1600, imageQuality: 80, limit: _maxPhotos)
        : [?await picker.pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80)];
    if (files.isEmpty || !mounted) return;
    final picked = files.take(_maxPhotos).toList();
    setState(() {
      _uploading = true;
      _uploadDone = 0;
      _uploadTotal = picked.length;
    });
    var added = 0;
    Object? error;
    for (final file in picked) {
      try {
        final bytes = await file.readAsBytes();
        final name = file.name;
        final ext = name.contains('.') ? name.split('.').last : 'jpg';
        final meta = await readPhotoMeta(bytes);
        await Repository.uploadPhoto(bathroomId: widget.id, bytes: bytes, extension: ext, meta: meta);
        added++;
      } catch (e) {
        error ??= e;
      }
      if (mounted) setState(() => _uploadDone++);
    }
    if (!mounted) return;
    setState(() => _uploading = false);
    if (error != null && added == 0) {
      showSnack(context, friendlyError(error));
    } else if (error != null) {
      showSnack(context, '$added of ${picked.length} photos added. Some didn\'t upload.');
    } else {
      showSnack(context, added == 1 ? 'Photo added. Thanks!' : '$added photos added. Thanks!');
    }
    if (added > 0) {
      AppScope.read(context).refreshUser();
      _load();
    }
  }

  Future<void> _report({String? reviewId, String? photoId}) async {
    if (!await _requireSignIn() || !mounted) return;
    final sent = await showReportDialog(
      context,
      bathroomId: reviewId == null && photoId == null ? widget.id : null,
      reviewId: reviewId,
      photoId: photoId,
    );
    if (sent && mounted) showSnack(context, 'Thanks — a moderator will take a look.');
  }

  Future<void> _modAction(Future<void> Function() action, String done) async {
    try {
      await action();
      if (!mounted) return;
      showSnack(context, done);
      _load();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this bathroom?'),
        content: const Text('This permanently removes it with all its reviews and photos.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await Repository.deleteBathroom(widget.id);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final b = _b;
    if (b == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: _loading
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error ?? 'Not found'),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
        ),
      );
    }

    final theme = Theme.of(context);
    final uid = app.user?.id;
    final mine = uid != null && b.createdBy == uid;
    final canEdit = mine || app.role.isTrusted;
    final isStaff = app.role.isStaff;
    final fav = app.favorites.contains(b.id);
    final myReview = uid == null ? null : _reviews.where((r) => r.userId == uid).firstOrNull;
    final distance = app.location == null ? null : metersBetween(app.location!, b.point);

    return Scaffold(
      appBar: AppBar(
        title: Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: fav ? 'Remove from favorites' : 'Add to favorites',
            icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
                color: fav ? theme.colorScheme.error : null),
            onPressed: _favorite,
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              switch (v) {
                case 'edit':
                  _edit();
                case 'report':
                  _report();
                case 'close':
                  _modAction(() => Repository.setBathroomStatus(b.id, BathroomStatus.closed),
                      'Marked closed');
                case 'reopen':
                  _modAction(() => Repository.setBathroomStatus(b.id, BathroomStatus.active),
                      'Reopened');
                case 'hide':
                  _modAction(() => Repository.setBathroomStatus(b.id, BathroomStatus.hidden),
                      'Hidden from everyone but moderators');
                case 'verify':
                  _modAction(() => Repository.verifyBathroom(b.id), 'Verified — the adder\'s points are confirmed');
                case 'delete':
                  _delete();
              }
            },
            itemBuilder: (context) => [
              if (canEdit) const PopupMenuItem(value: 'edit', child: Text('Edit details')),
              const PopupMenuItem(value: 'report', child: Text('Report a problem')),
              if (isStaff) ...[
                const PopupMenuDivider(),
                if (b.status != BathroomStatus.closed)
                  const PopupMenuItem(value: 'close', child: Text('Mark closed')),
                if (b.status != BathroomStatus.active)
                  const PopupMenuItem(value: 'reopen', child: Text('Make active')),
                if (b.status != BathroomStatus.hidden)
                  const PopupMenuItem(value: 'hide', child: Text('Hide')),
                if (b.verifiedAt == null)
                  const PopupMenuItem(value: 'verify', child: Text('Verify (confirm adder\'s points)')),
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            _photoStrip(),
            if (b.status != BathroomStatus.active)
              MaterialBanner(
                content: Text(switch (b.status) {
                  BathroomStatus.closed => 'Reported permanently closed.',
                  BathroomStatus.hidden => 'Hidden — only moderators can see this.',
                  BathroomStatus.pending => 'Waiting for moderator approval.',
                  BathroomStatus.active => '',
                }),
                leading: const Icon(Icons.info_outline),
                actions: const [SizedBox.shrink()],
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ScoreBadge(rating: b.overall, large: true),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.name, style: theme.textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Row(children: [
                          StarRow(value: b.overall ?? 0),
                          const SizedBox(width: 6),
                          Text('${b.reviewCount} review${b.reviewCount == 1 ? '' : 's'}'),
                        ]),
                        const SizedBox(height: 2),
                        Text(
                          [
                            b.placeType.label,
                            if (distance != null) formatDistance(distance),
                          ].join(' · '),
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => openDirections(b.point),
                      icon: const Icon(Icons.directions),
                      label: const Text('Directions'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _review,
                      icon: const Icon(Icons.rate_review_outlined),
                      label: Text(myReview == null ? 'Review' : 'Edit review'),
                    ),
                  ),
                ],
              ),
            ),
            _visitsPanel(),
            const SizedBox(height: 8),
            _infoTile(Icons.key_outlined, 'Access', [
              b.access.label,
              if (b.access == AccessType.code && (b.accessCode ?? '').isNotEmpty)
                'Code: ${b.accessCode}',
            ].join(' — ')),
            _infoTile(Icons.schedule, 'Hours', b.open24h ? 'Open 24 hours' : (b.hours ?? 'Not listed')),
            if ((b.address ?? '').isNotEmpty) _infoTile(Icons.place_outlined, 'Address', b.address!),
            if ((b.description ?? '').isNotEmpty)
              _infoTile(Icons.notes, 'How to find it', b.description!),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: AmenityChips(bathroom: b),
            ),
            _section('Ratings'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  for (final c in RatingCategory.values)
                    RatingBarRow(label: c.label, value: b.averages[c]),
                ],
              ),
            ),
            _section('Location'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 180,
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: b.point,
                      initialZoom: 17,
                      interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                      onTap: (_, _) => openDirections(b.point),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: AppConfig.tileUrl,
                        userAgentPackageName: AppConfig.packageName,
                      ),
                      MarkerLayer(markers: [
                        Marker(
                          point: b.point,
                          width: 40,
                          height: 40,
                          alignment: Alignment.topCenter,
                          child: BathroomPin(bathroom: b),
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(
                '${b.latitude.toStringAsFixed(5)}, ${b.longitude.toStringAsFixed(5)}'
                ' · ${b.locationSource == 'manual' ? 'placed by hand' : 'GPS'}'
                ' · ${AppConfig.tileAttribution}',
                style: theme.textTheme.bodySmall,
              ),
            ),
            _stallSection(),
            _section('Reviews (${_reviews.where((r) => !r.isHidden).length})'),
            if (_reviews.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text('No reviews yet. Been here? Leave the first one.'),
              ),
            for (final r in _reviews) _reviewTile(r, uid, isStaff),
            if (b.createdAt != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: Row(
                  children: [
                    Text('Added by ', style: theme.textTheme.bodySmall),
                    Flexible(
                      child: PlayerTag(
                        player: b.addedBy,
                        avatarSize: 24,
                        isMe: b.createdBy == uid,
                        trailing: timeAgo(b.createdAt),
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _photoStrip() {
    final app = AppScope.of(context);
    final uid = app.user?.id;
    return SizedBox(
      height: 190,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        children: [
          for (final (index, p) in _photos.indexed)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => _viewPhoto(index, uid: uid),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Opacity(
                        opacity: p.isHidden ? 0.4 : 1,
                        child: Image.network(
                          p.url,
                          width: 220,
                          height: 178,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                              width: 220, color: Colors.black12, child: const Icon(Icons.broken_image)),
                        ),
                      ),
                    ),
                    if (p.date != null)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          color: const Color(0xCC000000),
                          child: Text(
                            photoDate(p.date!).toUpperCase(),
                            style: const TextStyle(fontFamily: pixelDisplay, fontSize: 8, color: Colors.white),
                          ),
                        ),
                      ),
                    if (p.uploader != null)
                      Positioned(
                        left: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(2, 2, 8, 2),
                          decoration: BoxDecoration(
                            color: const Color(0xCC000000),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: PlayerTag(
                            player: p.uploader,
                            avatarSize: 22,
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          SizedBox(
            width: 140,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _uploading ? null : _addPhoto,
              child: _uploading
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        if (_uploadTotal > 1) ...[
                          const SizedBox(height: 8),
                          Text('${_uploadDone + 1 > _uploadTotal ? _uploadTotal : _uploadDone + 1} of $_uploadTotal'),
                        ],
                      ],
                    )
                  : const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_a_photo_outlined, size: 32),
                        SizedBox(height: 6),
                        Text('Add photos'),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _viewPhoto(int index, {required String? uid}) async {
    final isStaff = AppScope.read(context).role.isStaff;
    final picked = await showPhotoGallery(
      context,
      photos: _photos,
      initialIndex: index,
      canDelete: (p) => p.userId == uid || isStaff,
      isStaff: isStaff,
      isMine: (p) => p.userId == uid,
    );
    if (picked == null || !mounted) return;
    final p = picked.photo;
    switch (picked.action) {
      case 'report':
        _report(photoId: p.id);
      case 'block':
        _block(p.uploader);
      case 'hide':
        _modAction(() => Repository.setPhotoHidden(p.id, !p.isHidden), 'Updated photo');
      case 'delete':
        _modAction(() => Repository.deletePhoto(p), 'Photo deleted');
    }
  }

  Widget _visitsPanel() {
    final theme = Theme.of(context);
    final v = _visits;
    final mineLine = v.mine == 0
        ? 'You haven\'t checked in yet.'
        : 'You: ${v.mine} visit${v.mine == 1 ? '' : 's'}, last ${timeAgo(v.myLast)}';
    final recent = v.myLast != null && DateTime.now().difference(v.myLast!) < const Duration(hours: 4);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: PixelBox(
        shadow: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${v.visits}', style: const TextStyle(fontFamily: pixelDisplay, fontSize: 20, color: Palette.gold)),
                  const SizedBox(height: 4),
                  Text(
                    '${v.visits == 1 ? 'visit' : 'visits'} · ${v.visitors} ${v.visitors == 1 ? 'person' : 'people'}'
                    '${v.lastVisit != null ? ' · last ${timeAgo(v.lastVisit)}' : ''}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  Text(mineLine, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: _checkingIn || recent ? null : _checkIn,
              icon: _checkingIn
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(recent ? Icons.check : Icons.where_to_vote_outlined),
              label: Text(recent ? 'CHECKED IN' : "I'M HERE"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stallSection() {
    final uid = AppScope.of(context).user?.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section('Writing on the stall (${_notes.where((n) => !n.isHidden).length})'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _noteText,
                maxLength: 280,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(fontFamily: pixelBody, fontSize: 17, color: stallInks[_ink]),
                decoration: const InputDecoration(hintText: 'Leave a note for the next visitor…'),
                onSubmitted: (_) => _write(),
              ),
              Row(
                children: [
                  for (var i = 0; i < stallInks.length; i++)
                    Semantics(
                      button: true,
                      selected: i == _ink,
                      label: 'Marker colour ${i + 1}',
                      child: GestureDetector(
                        onTap: () => setState(() => _ink = i),
                        child: Container(
                          width: 24,
                          height: 24,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: stallInks[i],
                            border: Border.all(
                              color: i == _ink ? Palette.gold : Colors.transparent,
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _writing ? null : _write,
                    child: Text(_writing ? '…' : 'SCRIBBLE'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              StallWall(notes: _notes, myId: uid, onLongPress: _noteMenu),
              const SizedBox(height: 4),
              Text('Long-press a note to report it, block its writer, or delete it.', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _toggleHelpful(Review r) async {
    if (!await _requireSignIn() || !mounted) return;
    final on = !_helpful.contains(r.id);
    setState(() => on ? _helpful.add(r.id) : _helpful.remove(r.id));
    try {
      await Repository.setHelpful(r.id, on);
      final fresh = await Repository.reviews(widget.id);
      if (mounted) setState(() => _reviews = _unblocked(fresh, (r) => r.userId));
    } catch (e) {
      if (!mounted) return;
      setState(() => on ? _helpful.remove(r.id) : _helpful.add(r.id));
      showSnack(context, friendlyError(e));
    }
  }

  Widget _reviewTile(Review r, String? uid, bool isStaff) {
    final theme = Theme.of(context);
    final mine = r.userId == uid;
    final details = [
      for (final c in RatingCategory.values.skip(1))
        if (r.ratings[c] != null) '${c.label} ${r.ratings[c]}',
    ].join(' · ');
    return Opacity(
      opacity: r.isHidden ? 0.45 : 1,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
        title: PlayerTag(
          player: r.author,
          isMe: mine,
          trailing: '${timeAgo(r.createdAt)}${r.isHidden ? ' · hidden' : ''}',
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 36),
              child: StarRow(value: r.overall.toDouble(), size: 15),
            ),
            if ((r.comment ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 36),
                child: Text(r.comment!, style: theme.textTheme.bodyMedium),
              ),
            if (details.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 36),
                child: Text(details, style: theme.textTheme.bodySmall),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 30),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: mine ? null : () => _toggleHelpful(r),
                    icon: Icon(_helpful.contains(r.id) ? Icons.thumb_up : Icons.thumb_up_outlined, size: 16),
                    label: Text(r.helpfulCount > 0 ? 'HELPFUL · ${r.helpfulCount}' : 'HELPFUL'),
                  ),
                ],
              ),
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (v) {
            switch (v) {
              case 'edit':
                _review();
              case 'delete':
                _modAction(() => Repository.deleteReview(r.id), 'Review deleted');
              case 'report':
                _report(reviewId: r.id);
              case 'block':
                _block(r.author);
              case 'hide':
                _modAction(() => Repository.setReviewHidden(r.id, !r.isHidden), 'Updated review');
            }
          },
          itemBuilder: (context) => [
            if (mine) const PopupMenuItem(value: 'edit', child: Text('Edit')),
            if (mine || isStaff) const PopupMenuItem(value: 'delete', child: Text('Delete')),
            if (!mine) const PopupMenuItem(value: 'report', child: Text('Report review')),
            if (!mine && r.author != null) PopupMenuItem(value: 'block', child: Text('Block ${r.author!.username}')),
            if (isStaff)
              PopupMenuItem(value: 'hide', child: Text(r.isHidden ? 'Unhide' : 'Hide')),
          ],
        ),
      ),
    );
  }

  Widget _infoTile(IconData icon, String label, String value) => ListTile(
        dense: true,
        leading: Icon(icon),
        title: Text(label),
        subtitle: Text(value, style: Theme.of(context).textTheme.bodyMedium),
      );

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      );
}

/// Asks what's wrong and files a report. Returns true if one was sent.
Future<bool> showReportDialog(
  BuildContext context, {
  String? bathroomId,
  String? reviewId,
  String? photoId,
  String? stallNoteId,
}) async {
  var reason = bathroomId != null ? ReportReason.closed : ReportReason.inappropriate;
  final details = TextEditingController();
  final reasons = bathroomId != null
      ? ReportReason.values
      : const [ReportReason.inappropriate, ReportReason.wrong_info, ReportReason.other];
  final sent = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: const Text('Report a problem'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioGroup<ReportReason>(
                groupValue: reason,
                onChanged: (v) => setLocal(() => reason = v ?? reason),
                child: Column(
                  children: [
                    for (final r in reasons)
                      RadioListTile<ReportReason>(
                        value: r,
                        title: Text(r.label),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ),
              TextField(
                controller: details,
                maxLength: 1000,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Details (optional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              try {
                await Repository.report(
                  reason: reason,
                  details: details.text,
                  bathroomId: bathroomId,
                  reviewId: reviewId,
                  photoId: photoId,
                  stallNoteId: stallNoteId,
                );
                if (context.mounted) Navigator.pop(context, true);
              } catch (e) {
                if (context.mounted) showSnack(context, friendlyError(e));
              }
            },
            child: const Text('Send'),
          ),
        ],
      ),
    ),
  );
  details.dispose();
  return sent == true;
}
