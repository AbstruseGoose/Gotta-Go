import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../avatar/throne.dart';
import '../avatar/throne_view.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../util/sfx.dart';
import '../widgets/common.dart';

enum _Tab { throne, seat, floor, walls, extras }

/// Build your avatar: a pixel bathroom around your throne.
class ThroneBuilderScreen extends StatefulWidget {
  const ThroneBuilderScreen({super.key});

  @override
  State<ThroneBuilderScreen> createState() => _ThroneBuilderScreenState();
}

class _ThroneBuilderScreenState extends State<ThroneBuilderScreen> {
  ThroneConfig? _draft;
  _Tab _tab = _Tab.throne;
  bool _lightOn = true;
  bool _flushing = false;
  bool _saving = false;
  Timer? _flushTimer;

  @override
  void initState() {
    super.initState();
    ThroneArt.load();
  }

  @override
  void dispose() {
    _flushTimer?.cancel();
    super.dispose();
  }

  void _flush() {
    _flushTimer?.cancel();
    Sfx.flush();
    setState(() => _flushing = true);
    _flushTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _flushing = false);
    });
  }

  void _toggleLight() {
    Sfx.click();
    setState(() => _lightOn = !_lightOn);
  }

  void _set(ThroneConfig c) => setState(() => _draft = c);

  Future<void> _save(int points) async {
    final app = AppScope.read(context);
    if (!app.signedIn) {
      final ok = await context.push<bool>('/signin');
      if (ok != true || !mounted) return;
    }
    final draft = _draft!;
    if (draft.minPoints > (app.profile?.points ?? 0)) {
      showSnack(context, 'That look needs ${draft.minPoints} points.');
      return;
    }
    setState(() => _saving = true);
    try {
      await Repository.saveAvatar(draft);
      await app.refreshUser();
      if (!mounted) return;
      showSnack(context, 'Saved. Your throne shows on every post.');
      context.pop();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final points = app.profile?.points ?? 0;
    final draft = _draft ??= app.profile?.avatar ?? ThroneConfig.basic;
    final needed = draft.minPoints;
    final dirty = draft != (app.profile?.avatar ?? ThroneConfig.basic);
    final wide = MediaQuery.sizeOf(context).width >= 900;

    final left = <Widget>[
      _preview(draft),
      const SizedBox(height: 12),
      _summary(draft, needed, points),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [
        _pixelButton('FLUSH', Palette.water, _flush),
        _pixelButton('LIGHT', Palette.gold, _toggleLight),
        _soundToggle(),
        _pixelButton('RESET TO FREE', Palette.of(context).surface, () => _set(ThroneConfig.basic)),
      ]),
      const SizedBox(height: 14),
      _rankPanel(points),
    ];

    final right = <Widget>[
      _tabs(),
      const SizedBox(height: 12),
      ..._sections(draft, points),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('THRONE BUILDER'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              onPressed: dirty && !_saving && needed <= points ? () => _save(points) : null,
              child: Text(_saving ? 'SAVING…' : 'SAVE'),
            ),
          ),
        ],
      ),
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 520,
                  child: ListView(padding: const EdgeInsets.all(20), children: left),
                ),
                Expanded(child: ListView(padding: const EdgeInsets.all(20), children: right)),
              ],
            )
          : Column(
              children: [
                _stickyPreview(draft, needed, points),
                _tabStrip(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
                    children: [
                      ..._sections(draft, points),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: _pixelButton(
                            'RESET TO FREE', Palette.of(context).surface, () => _set(ThroneConfig.basic)),
                      ),
                      const SizedBox(height: 16),
                      _rankPanel(points),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _preview(ThroneConfig draft) {
    return PixelBox(
      padding: EdgeInsets.zero,
      color: throneRoomBg,
      child: AspectRatio(aspectRatio: 480 / 450, child: _canvas(draft)),
    );
  }

  /// The room itself: tap the throne to flush, the switch or lamp for the light.
  Widget _canvas(ThroneConfig draft) {
    return LayoutBuilder(
          builder: (context, box) {
            return GestureDetector(
              onTapUp: (d) {
                final a = ThronePainter.toArt(d.localPosition, box.biggest);
                final onSwitch = Rect.fromLTWH(289, 139, 36, 36).contains(a) ||
                    Rect.fromLTWH(296, 86, 46, 46).contains(a);
                if (onSwitch) {
                  _toggleLight();
                } else if (Rect.fromLTWH(84, 100, 237, 202).contains(a)) {
                  _flush();
                }
              },
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Semantics(
                      image: true,
                      label: 'Pixel avatar: ${throneColors[draft.throneColor]!.name} '
                          '${thrones[draft.throne]!.name} with ${seats[draft.seat]!.name}, '
                          '${floors[draft.floor]!.name} floor and ${walls[draft.walls]!.name} walls',
                      child: ThroneView(config: draft, lightOn: _lightOn, flushing: _flushing),
                    ),
                  ),
                  if (_flushing)
                    Align(
                      alignment: const Alignment(0.25, -0.62),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xFF1A1C2C), width: 3),
                          boxShadow: const [BoxShadow(color: Color(0xFF1A1C2C), offset: Offset(4, 4))],
                        ),
                        child: const Text('FLUSH!',
                            style: TextStyle(fontFamily: pixelDisplay, fontSize: 12, color: Color(0xFF1A1C2C))),
                      ),
                    ),
                ],
              ),
            );
          },
        );
  }

  /// Phone layout: the room stays pinned on screen while you edit below it.
  Widget _stickyPreview(ThroneConfig draft, int needed, int points) {
    final p = Palette.of(context);
    final screen = MediaQuery.sizeOf(context);
    final height = (screen.width * 450 / 480).clamp(180.0, screen.height * 0.38);
    final ok = points >= needed;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: throneRoomBg,
        border: Border(bottom: BorderSide(color: p.border, width: 3)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Center(child: AspectRatio(aspectRatio: 480 / 450, child: _canvas(draft))),
          ),
          Positioned(
            left: 8,
            top: 8,
            child: PixelTag(
              needed == 0 ? 'BASIC' : ok ? 'UNLOCKED' : 'NEEDS $needed PTS',
              color: needed == 0 ? Palette.mint : ok ? Palette.gold : Palette.lavender,
            ),
          ),
          Positioned(
            left: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              color: const Color(0xCC12131F),
              child: Text(
                thrones[draft.throne]!.name,
                style: const TextStyle(fontFamily: pixelBody, fontSize: 14, color: Color(0xFFF4EFE2)),
              ),
            ),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _iconButton(Icons.water_drop, 'Flush', Palette.water, _flush),
                const SizedBox(height: 6),
                _iconButton(_lightOn ? Icons.lightbulb : Icons.lightbulb_outline, 'Light switch',
                    Palette.gold, _toggleLight),
                const SizedBox(height: 6),
                ValueListenableBuilder<bool>(
                  valueListenable: Sfx.muted,
                  builder: (context, muted, _) => _iconButton(
                    muted ? Icons.volume_off : Icons.volume_up,
                    muted ? 'Sound off' : 'Sound on',
                    const Color(0xFFF4EFE2),
                    () => Sfx.setMuted(!muted),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconButton(IconData icon, String tooltip, Color color, VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color,
        shape: const RoundedRectangleBorder(side: BorderSide(color: Color(0xFF1A1C2C), width: 3)),
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 20, color: const Color(0xFF1A1C2C), semanticLabel: tooltip),
          ),
        ),
      ),
    );
  }

  Widget _soundToggle() {
    return ValueListenableBuilder<bool>(
      valueListenable: Sfx.muted,
      builder: (context, muted, _) => _pixelButton(
        muted ? 'SOUND OFF' : 'SOUND ON',
        Palette.of(context).surface,
        () => Sfx.setMuted(!muted),
      ),
    );
  }

  /// Tabs in one scrollable row, right under the pinned room.
  Widget _tabStrip() {
    final p = Palette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.border, width: 3)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            for (final t in _Tab.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Semantics(
                  selected: _tab == t,
                  button: true,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _tab == t ? Palette.gold : p.surfaceAlt,
                      foregroundColor: _tab == t ? p.ink : p.text,
                      minimumSize: const Size(44, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: () => setState(() => _tab = t),
                    child: Text(t.name.toUpperCase()),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _summary(ThroneConfig draft, int needed, int points) {
    final theme = Theme.of(context);
    final p = Palette.of(context);
    final ok = points >= needed;
    return PixelBox(
      shadow: false,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: throneColors[draft.throneColor]!.color,
              border: Border.all(color: p.border, width: 3),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(thrones[draft.throne]!.name, style: theme.textTheme.titleMedium),
                Text(
                  '${throneColors[draft.throneColor]!.name} · ${seats[draft.seat]!.name} · ${floors[draft.floor]!.name}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          PixelTag(
            needed == 0 ? 'BASIC' : ok ? 'UNLOCKED' : 'NEEDS $needed PTS',
            color: needed == 0 ? Palette.mint : ok ? Palette.gold : Palette.lavender,
          ),
        ],
      ),
    );
  }

  Widget _rankPanel(int points) {
    final theme = Theme.of(context);
    final rank = rankFor(points);
    final next = nextRank(points);
    return PixelBox(
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rank.name, style: theme.textTheme.titleMedium?.copyWith(color: Palette.gold)),
          const SizedBox(height: 4),
          Text('$points lifetime points', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 4),
          Text(
            next == null ? 'Every throne unlocked.' : 'Next: ${next.name} at ${next.points} — ${next.unlocks}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text('Rate a bathroom +1 · Add one up to +3. Points never get spent.',
              style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _pixelButton(String label, Color color, VoidCallback onTap) {
    final p = Palette.of(context);
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: color == p.surface ? p.text : p.ink,
      ),
      onPressed: onTap,
      child: Text(label),
    );
  }

  Widget _tabs() {
    final p = Palette.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in _Tab.values)
          Semantics(
            selected: _tab == t,
            button: true,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _tab == t ? Palette.gold : p.surfaceAlt,
                foregroundColor: _tab == t ? p.ink : p.text,
              ),
              onPressed: () => setState(() => _tab = t),
              child: Text(t.name.toUpperCase()),
            ),
          ),
      ],
    );
  }

  List<Widget> _sections(ThroneConfig c, int points) {
    Widget section(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Palette.gold)),
              const SizedBox(height: 10),
              child,
            ],
          ),
        );

    Widget options(String key, Map<String, CatalogEntry> list, void Function(String id) pick) {
      return _OptionGrid(
        items: [
          for (final e in list.entries)
            _Option(
              label: e.value.name,
              note: e.value.note,
              selected: c.value(key) == e.key,
              cost: e.value.cost,
              effective: key == 'throne' ? e.value.cost : c.costOf(key, e.key, e.value.cost),
              points: points,
              onTap: () => pick(e.key),
            ),
        ],
      );
    }

    Widget swatches(String key) => _Swatches(
          selected: c.value(key),
          costOf: (id) => c.costOf(key, id, throneColors[id]!.cost),
          points: points,
          onPick: (id) => _set(c.copyWith({key: id})),
        );

    switch (_tab) {
      case _Tab.throne:
        return [
          section('Throne', options('throne', thrones, (id) => _set(c.withThrone(id)))),
          section('Throne colour', swatches('throneColor')),
        ];
      case _Tab.seat:
        return [
          section('Seat', options('seat', seats, (id) => _set(c.copyWith({'seat': id})))),
          section('Seat colour', swatches('seatColor')),
        ];
      case _Tab.floor:
        return [
          section('Floor', options('floor', floors, (id) => _set(c.copyWith({'floor': id})))),
          section('Floor colour', swatches('floorColor')),
          if (patternedFloors.contains(c.floor)) section('Pattern colour', swatches('floorAccent')),
        ];
      case _Tab.walls:
        return [
          section('Walls', options('walls', walls, (id) => _set(c.copyWith({'walls': id})))),
          section('Wall colour', swatches('wallColor')),
          section('Lower trim colour', swatches('trimColor')),
        ];
      case _Tab.extras:
        return [
          section('Wall art', options('wallArt', wallArt, (id) => _set(c.copyWith({'wallArt': id})))),
          section(
            'Accessories',
            _OptionGrid(items: [
              _Option(
                label: 'Accessories on',
                note: 'Paper, brush, plunger, mat',
                selected: c.accessories,
                cost: 0,
                effective: 0,
                points: points,
                onTap: () => _set(c.copyWith({'accessories': true})),
              ),
              _Option(
                label: 'Accessories off',
                note: 'Just the throne',
                selected: !c.accessories,
                cost: 0,
                effective: 0,
                points: points,
                onTap: () => _set(c.copyWith({'accessories': false})),
              ),
            ]),
          ),
        ];
    }
  }
}

class _Option {
  const _Option({
    required this.label,
    required this.note,
    required this.selected,
    required this.cost,
    required this.effective,
    required this.points,
    required this.onTap,
  });
  final String label;
  final String note;
  final bool selected;
  final int cost;
  final int effective;
  final int points;
  final VoidCallback onTap;

  bool get locked => points < effective;
}

class _OptionGrid extends StatelessWidget {
  const _OptionGrid({required this.items});
  final List<_Option> items;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth >= 560 ? 3 : 2;
      final w = (box.maxWidth - (cols - 1) * 8) / cols;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in items)
            SizedBox(
              width: w,
              child: Semantics(
                button: true,
                selected: o.selected,
                label: '${o.label}${o.locked ? ', locked, needs ${o.effective} points' : ''}',
                child: Material(
                  color: o.selected
                      ? Palette.gold.withValues(alpha: 0.22)
                      : o.locked
                          ? p.surfaceAlt.withValues(alpha: 0.6)
                          : p.surfaceAlt,
                  shape: RoundedRectangleBorder(
                    side: BorderSide(color: o.selected ? Palette.gold : p.border, width: 3),
                  ),
                  child: InkWell(
                    onTap: o.onTap,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(o.label,
                              style: theme.textTheme.titleSmall
                                  ?.copyWith(color: o.locked ? p.muted : p.text)),
                          const SizedBox(height: 2),
                          Text(o.note, style: theme.textTheme.bodySmall),
                          const SizedBox(height: 8),
                          o.cost == 0
                              ? const PixelTag('BASIC', color: Palette.mint)
                              : o.locked
                                  ? PixelTag('LOCKED · ${o.effective} PTS', color: Palette.lavender)
                                  : PixelTag(o.effective < o.cost ? 'BUNDLED' : '${o.cost} PTS',
                                      color: Palette.gold),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

class _Swatches extends StatelessWidget {
  const _Swatches({required this.selected, required this.costOf, required this.points, required this.onPick});
  final String selected;
  final int Function(String id) costOf;
  final int points;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final e in throneColors.entries)
          Builder(builder: (context) {
            final eff = costOf(e.key);
            final locked = points < eff;
            final on = selected == e.key;
            return Semantics(
              button: true,
              selected: on,
              label: '${e.value.name}${e.value.cost == 0 ? ' (Basic)' : locked ? ' (locked, needs $eff points)' : ' (unlocked)'}',
              child: Tooltip(
                message: e.value.name,
                child: GestureDetector(
                  onTap: () => onPick(e.key),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: e.value.color,
                      border: Border.all(color: p.border, width: 3),
                      boxShadow: on ? const [BoxShadow(color: Palette.gold, spreadRadius: 3)] : null,
                    ),
                    alignment: Alignment.bottomCenter,
                    child: locked
                        ? Container(
                            width: double.infinity,
                            height: double.infinity,
                            color: const Color(0x8C12131F),
                            alignment: Alignment.bottomCenter,
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text('$eff',
                                style: const TextStyle(
                                    fontFamily: pixelDisplay, fontSize: 7, color: Color(0xFFF4EFE2))),
                          )
                        : null,
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
