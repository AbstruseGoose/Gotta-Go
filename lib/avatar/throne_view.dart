import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show debugPrint, listEquals;
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import 'shop.dart';
import 'throne.dart';

/// Loads the pixel-art layers (assets/throne/*.png, 480×450 each) once.
class ThroneArt {
  static const names = [
    'mask_floor', 'mask_checker', 'mask_tiles', 'mask_planks', 'mask_diamond', 'mask_grid',
    'mask_wall', 'mask_trim', 'carpet', 'wall_pattern_shade', 'room_shading', 'room_frame',
    'flush',
    'acc_paper_holder', 'acc_paper_holder_mask', 'acc_paper_stack', 'acc_paper_stack_mask',
    'acc_mat_contour', 'acc_mat_contour_mask', 'acc_mat_round', 'acc_mat_round_mask',
    'acc_mat_shag', 'acc_mat_shag_mask',
    'acc_plunger_classic', 'acc_plunger_classic_mask', 'acc_plunger_bellows', 'acc_plunger_bellows_mask', 'dark_overlay', 'dark_lamp',
    'seat_mask_std', 'seat_mask_fuzzy', 'seat_std', 'seat_fuzzy', 'seat_tex_wood', 'seat_tex_gilded',
    'body_classic', 'body_fifties', 'body_victorian', 'body_seventies', 'body_space',
    'body_mask_classic', 'body_mask_fifties', 'body_mask_victorian', 'body_mask_seventies', 'body_mask_space',
    'det_classic', 'det_fifties', 'det_victorian', 'det_seventies', 'det_space',
    'wall_stripes', 'wall_dots', 'wall_subway', 'wall_paneling', 'wall_damask', 'wall_metal',
    'art_gottago', 'art_clock', 'art_portrait', 'art_sunburst', 'art_porthole',
  ];

  static Map<String, ui.Image>? _images;
  static Future<Map<String, ui.Image>>? _loading;

  static Map<String, ui.Image>? get ready => _images;

  static Future<Map<String, ui.Image>> load() => _loading ??= _load();

  static Future<Map<String, ui.Image>> _load() async {
    final out = <String, ui.Image>{};
    await Future.wait(names.map((n) async {
      final data = await rootBundle.load('assets/throne/$n.png');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      out[n] = (await codec.getNextFrame()).image;
    }));
    _images = out;
    return out;
  }
}

/// Seasonal extras' layers, fetched from their URLs once and kept. Animated
/// GIFs keep playing: [frames] ticks each time any extra shows a new frame.
class ExtraArt {
  static final _ready = <String, ui.Image>{};
  static final _loading = <String, Future<ui.Image?>>{};
  static final _streams = <String, (ImageStream, ImageStreamListener)>{};
  static final _previous = <String, ui.Image?>{};

  /// Bumps whenever an animated extra moves to its next frame.
  static final frames = ValueNotifier<int>(0);

  static ui.Image? ready(String url) => _ready[url];

  /// Tests and screenshots: use this image for [url] instead of fetching.
  static void preload(String url, ui.Image image) {
    _ready[url] = image;
    _loading[url] = Future.value(image);
  }

  static Future<ui.Image?> load(String url) => _loading[url] ??= _fetch(url);

  static Future<ui.Image?> _fetch(String url) {
    final done = Completer<ui.Image?>();
    final stream = NetworkImage(url).resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener((info, _) {
      // Free the frame before last: the last one may still be on screen.
      _previous[url]?.dispose();
      _previous[url] = _ready[url];
      _ready[url] = info.image.clone();
      info.dispose();
      if (!done.isCompleted) {
        done.complete(_ready[url]);
      } else {
        frames.value++;
      }
    }, onError: (Object e, StackTrace? _) {
      debugPrint('extra art failed: $url $e');
      _loading.remove(url);
      _streams.remove(url);
      if (!done.isCompleted) done.complete(null);
    });
    // Stay subscribed so animated extras keep playing.
    stream.addListener(listener);
    _streams[url] = (stream, listener);
    return done.future;
  }
}

/// One extra layer, ready to draw.
typedef ExtraLayer = ({ui.Image image, bool front});

/// Canvas size of the art, and the throne close-up used for small avatars.
const throneCanvas = Size(480, 450);
const throneCrop = Rect.fromLTWH(60, 70, 290, 290);

/// Default room background (the builder's panel colour).
const throneRoomBg = Color(0xFF24263D);

/// Draws a Throne Builder room.
class ThroneView extends StatefulWidget {
  const ThroneView({
    super.key,
    required this.config,
    this.closeUp = false,
    this.lightOn = true,
    this.flushing = false,
    this.background = throneRoomBg,
  });

  final ThroneConfig config;

  /// Crop to the throne — for avatars on posts and lists.
  final bool closeUp;
  final bool lightOn;
  final bool flushing;
  final Color? background;

  @override
  State<ThroneView> createState() => _ThroneViewState();
}

class _ThroneViewState extends State<ThroneView> {
  Map<String, ui.Image>? _images = ThroneArt.ready;

  @override
  void initState() {
    super.initState();
    if (_images == null) {
      ThroneArt.load().then((imgs) {
        if (mounted) setState(() => _images = imgs);
      });
    }
    ShopCatalog.extras.addListener(_changed);
    ExtraArt.frames.addListener(_frame);
  }

  @override
  void dispose() {
    ShopCatalog.extras.removeListener(_changed);
    ExtraArt.frames.removeListener(_frame);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _frame() {
    if (mounted && widget.config.extras.isNotEmpty) setState(() {});
  }

  /// The worn extras whose art is ready; starts loading the rest.
  List<ExtraLayer> _extras() {
    final out = <ExtraLayer>[];
    for (final id in widget.config.extras) {
      final e = ShopCatalog.byId(id);
      if (e == null) continue;
      final img = ExtraArt.ready(e.artUrl);
      if (img != null) {
        out.add((image: img, front: e.front));
      } else {
        ExtraArt.load(e.artUrl).then((i) {
          if (i != null) _changed();
        });
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final imgs = _images;
    if (imgs == null) {
      return ColoredBox(color: widget.background ?? Colors.transparent);
    }
    return CustomPaint(
      painter: ThronePainter(
        images: imgs,
        extras: _extras(),
        config: widget.config,
        closeUp: widget.closeUp,
        lightOn: widget.lightOn,
        flushing: widget.flushing,
        background: widget.background,
      ),
      size: Size.infinite,
    );
  }
}

class ThronePainter extends CustomPainter {
  ThronePainter({
    required this.images,
    required this.config,
    this.extras = const [],
    this.closeUp = false,
    this.lightOn = true,
    this.flushing = false,
    this.background,
  });

  final Map<String, ui.Image> images;
  final ThroneConfig config;
  final List<ExtraLayer> extras;
  final bool closeUp;
  final bool lightOn;
  final bool flushing;
  final Color? background;

  static const _floorMasks = {
    'checker': 'mask_checker',
    'planks': 'mask_planks',
    'tiles': 'mask_tiles',
    'diamond': 'mask_diamond',
    'grid': 'mask_grid',
  };

  /// Maps a point in widget coordinates to art coordinates (480×450 space).
  static Offset toArt(Offset local, Size size, {bool closeUp = false}) {
    final src = closeUp ? throneCrop : Offset.zero & throneCanvas;
    final scale = math.min(size.width / src.width, size.height / src.height);
    final dx = (size.width - src.width * scale) / 2;
    final dy = (size.height - src.height * scale) / 2;
    return Offset((local.dx - dx) / scale + src.left, (local.dy - dy) / scale + src.top);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final src = closeUp ? throneCrop : Offset.zero & throneCanvas;
    final scale = math.min(size.width / src.width, size.height / src.height);
    final c = config;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (background != null) canvas.drawRect(Offset.zero & size, Paint()..color = background!);
    canvas.translate((size.width - src.width * scale) / 2, (size.height - src.height * scale) / 2);
    canvas.scale(scale);
    canvas.translate(-src.left, -src.top);

    final art = Offset.zero & throneCanvas;
    // One layer so the multiply passes only blend with the room itself.
    canvas.saveLayer(art, Paint());
    if (background != null) canvas.drawRect(art, Paint()..color = background!);

    void img(String name) {
      final i = images[name];
      if (i != null) canvas.drawImage(i, Offset.zero, Paint()..filterQuality = FilterQuality.none);
    }

    Paint tint(String colorId) => Paint()
      ..filterQuality = FilterQuality.none
      ..colorFilter = ColorFilter.mode(
          (throneColors[colorId] ?? throneColors['white']!).color, BlendMode.srcIn);

    void solid(String mask, String colorId) {
      final i = images[mask];
      if (i != null) canvas.drawImage(i, Offset.zero, tint(colorId));
    }

    void multiply(String mask, String colorId) {
      final i = images[mask];
      if (i != null) canvas.drawImage(i, Offset.zero, tint(colorId)..blendMode = BlendMode.multiply);
    }

    // Floor
    solid('mask_floor', c.floorColor);
    final pattern = _floorMasks[c.floor];
    if (pattern != null) solid(pattern, c.floorAccent);
    if (c.floor == 'carpet') img('carpet');
    // Walls
    solid('mask_wall', c.wallColor);
    solid('mask_trim', c.trimColor);
    if (c.walls != 'plain') {
      img('wall_pattern_shade');
      img('wall_${c.walls}');
    }
    img('room_shading');
    img('room_frame');
    if (c.wallArt != 'none') img('art_${c.wallArt}');
    void accessory(String kind, String style, String colorId) {
      if (style == 'none') return;
      img('acc_${kind}_$style');
      multiply('acc_${kind}_${style}_mask', colorId);
    }

    accessory('mat', c.mat, c.matColor);
    accessory('plunger', c.plunger, c.plungerColor);
    void extra(bool front) {
      for (final e in extras) {
        if (e.front == front) {
          canvas.drawImage(e.image, Offset.zero, Paint()..filterQuality = FilterQuality.none);
        }
      }
    }

    extra(false);
    // Throne
    img('body_${c.throne}');
    multiply('body_mask_${c.throne}', c.throneColor);
    img('det_${c.throne}');
    // Seat
    final fuzzy = c.seat == 'fuzzy';
    img(fuzzy ? 'seat_fuzzy' : 'seat_std');
    multiply(fuzzy ? 'seat_mask_fuzzy' : 'seat_mask_std', c.seatColor);
    if (c.seat == 'wood' || c.seat == 'gilded') img('seat_tex_${c.seat}');
    accessory('paper', c.paper, c.paperColor);
    extra(true);
    if (flushing) img('flush');
    if (!lightOn) {
      img('dark_overlay');
      img('dark_lamp');
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(ThronePainter old) =>
      old.config != config ||
      old.closeUp != closeUp ||
      old.lightOn != lightOn ||
      old.flushing != flushing ||
      old.background != background ||
      old.images != images ||
      !listEquals(old.extras.map((e) => e.image).toList(), extras.map((e) => e.image).toList());
}
