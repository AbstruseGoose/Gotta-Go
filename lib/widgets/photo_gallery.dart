import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../util/format.dart';
import 'player.dart';

/// "Dec 12, 2026"
String photoDate(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final l = d.toLocal();
  return '${months[l.month - 1]} ${l.day}, ${l.year}';
}

/// One line about a photo: "Taken Dec 12, 2026 · Pixel 8" or "Added 3 days ago".
String photoLine(Photo p) {
  final parts = <String>[
    if (p.takenAt != null) 'Taken ${photoDate(p.takenAt!)}' else if (p.createdAt != null) 'Added ${photoDate(p.createdAt!)}',
    if (p.camera != null) p.camera!,
    if (p.takenAt != null && p.createdAt != null) 'added ${timeAgo(p.createdAt)}',
  ];
  return parts.join(' · ');
}

/// What the person chose to do with a photo in the gallery.
typedef PhotoAction = ({String action, Photo photo});

/// Full-screen photos: swipe left and right, pinch to zoom.
/// Returns the action picked (report / hide / delete) for the photo on screen.
Future<PhotoAction?> showPhotoGallery(
  BuildContext context, {
  required List<Photo> photos,
  required int initialIndex,
  required bool Function(Photo) canDelete,
  required bool isStaff,
  bool Function(Photo)? isMine,
}) {
  return Navigator.of(context).push<PhotoAction>(
    PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, _, _) => _Gallery(
        photos: photos,
        initialIndex: initialIndex,
        canDelete: canDelete,
        isStaff: isStaff,
        isMine: isMine ?? (_) => false,
      ),
      transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
    ),
  );
}

class _Gallery extends StatefulWidget {
  const _Gallery({
    required this.photos,
    required this.initialIndex,
    required this.canDelete,
    required this.isStaff,
    required this.isMine,
  });
  final List<Photo> photos;
  final int initialIndex;
  final bool Function(Photo) canDelete;
  final bool isStaff;
  final bool Function(Photo) isMine;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  late final PageController _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _zoomed = false;
  final _zoom = <int, TransformationController>{};

  TransformationController _zoomFor(int i) => _zoom[i] ??= TransformationController()
    ..addListener(() {
      if (i != _index) return;
      final z = _zoom[i]!.value.getMaxScaleOnAxis() > 1.01;
      if (z != _zoomed) setState(() => _zoomed = z);
    });

  @override
  void dispose() {
    _pages.dispose();
    for (final c in _zoom.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _go(int delta) {
    final next = (_index + delta).clamp(0, widget.photos.length - 1);
    _pages.animateToPage(next, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.photos[_index];
    final wide = MediaQuery.sizeOf(context).width >= 700;
    const white = TextStyle(color: Colors.white);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pages,
              physics: _zoomed ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(),
              itemCount: widget.photos.length,
              onPageChanged: (i) => setState(() {
                _zoom[_index]?.value = Matrix4.identity();
                _index = i;
                _zoomed = false;
              }),
              itemBuilder: (_, i) => InteractiveViewer(
                transformationController: _zoomFor(i),
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: Opacity(
                    opacity: widget.photos[i].isHidden ? 0.5 : 1,
                    child: Image.network(
                      widget.photos[i].url,
                      fit: BoxFit.contain,
                      loadingBuilder: (_, child, progress) =>
                          progress == null ? child : const Center(child: CircularProgressIndicator()),
                      errorBuilder: (_, _, _) => const Icon(Icons.broken_image, color: Colors.white54, size: 48),
                    ),
                  ),
                ),
              ),
            ),
            // Top bar: close and position.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(4, 4, 12, 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xAA000000), Color(0x00000000)],
                  ),
                ),
                child: Row(children: [
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Spacer(),
                  if (widget.photos.length > 1)
                    Text('${_index + 1} / ${widget.photos.length}', style: white.copyWith(fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
            // Arrows for mouse users.
            if (wide && _index > 0)
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  tooltip: 'Previous',
                  iconSize: 40,
                  icon: const Icon(Icons.chevron_left, color: Colors.white70),
                  onPressed: () => _go(-1),
                ),
              ),
            if (wide && _index < widget.photos.length - 1)
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Next',
                  iconSize: 40,
                  icon: const Icon(Icons.chevron_right, color: Colors.white70),
                  onPressed: () => _go(1),
                ),
              ),
            // Bottom: who, when, and actions.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 24, 8, 8),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Color(0xCC000000), Color(0x00000000)],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (p.uploader != null)
                      PlayerTag(
                        player: p.uploader,
                        avatarSize: 26,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    const SizedBox(height: 4),
                    Text(photoLine(p), style: white.copyWith(fontSize: 13)),
                    if ((p.caption ?? '').isNotEmpty) Text(p.caption!, style: white),
                    if (widget.photos.length > 1) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < widget.photos.length && i < 20; i++)
                            Container(
                              width: i == _index ? 14 : 6,
                              height: 6,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              color: i == _index ? Colors.white : Colors.white38,
                            ),
                        ],
                      ),
                    ],
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      children: [
                        if (!widget.isMine(p)) ...[
                          TextButton(
                            onPressed: () => Navigator.pop(context, (action: 'report', photo: p)),
                            child: const Text('Report', style: white),
                          ),
                          if (p.uploader != null)
                            TextButton(
                              onPressed: () => Navigator.pop(context, (action: 'block', photo: p)),
                              child: Text('Block ${p.uploader!.username}', style: white),
                            ),
                        ],
                        if (widget.isStaff)
                          TextButton(
                            onPressed: () => Navigator.pop(context, (action: 'hide', photo: p)),
                            child: Text(p.isHidden ? 'Unhide' : 'Hide', style: white),
                          ),
                        if (widget.canDelete(p))
                          TextButton(
                            onPressed: () => Navigator.pop(context, (action: 'delete', photo: p)),
                            child: const Text('Delete', style: white),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
