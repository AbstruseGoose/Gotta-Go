import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../avatar/shop.dart';
import '../avatar/throne.dart';
import '../avatar/throne_view.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../util/sfx.dart';
import '../widgets/common.dart';

enum _Tab { seasonal, throne, seat, floor, walls, extras }

/// Build your avatar: a pixel bathroom around your throne.
class ThroneBuilderScreen extends StatefulWidget {
  const ThroneBuilderScreen({super.key});

  @override
  State<ThroneBuilderScreen> createState() => _ThroneBuilderScreenState();
}

class _ThroneBuilderScreenState extends State<ThroneBuilderScreen> {
  ThroneConfig? _draft;
  _Tab _tab = ShopCatalog.extras.value.any((e) => e.onSale) ? _Tab.seasonal : _Tab.throne;
  bool _lightOn = true;
  bool _flushing = false;
  bool _saving = false;
  Timer? _flushTimer;

  @override
  void initState() {
    super.initState();
    ThroneArt.load();
    ShopCatalog.extras.addListener(_catalogChanged);
    ShopCatalog.load(force: true);
  }

  void _catalogChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _flushTimer?.cancel();
    ShopCatalog.extras.removeListener(_catalogChanged);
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

  List<CartItem> _cartFor(ThroneConfig c, Set<String> owned) => c.cart(owned, extra: ShopCatalog.lookup);

  Future<void> _save() async {
    final app = AppScope.read(context);
    if (!app.signedIn) {
      final ok = await context.push<bool>('/signin');
      if (ok != true || !mounted) return;
    }
    final draft = _draft!;
    final cart = _cartFor(draft, app.owned);
    if (cart.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => _CheckoutDialog(items: cart, balance: app.profile?.balance ?? 0),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _saving = true);
    try {
      if (cart.isNotEmpty) {
        await app.buy(cart.map((i) => i.key).toList());
        Sfx.flush();
      }
      await Repository.saveAvatar(draft);
      await app.refreshUser();
      if (!mounted) return;
      showSnack(context, cart.isEmpty ? 'Saved. Your throne shows on every post.' : 'Bought and saved. Looking royal.');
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
    final balance = app.profile?.balance ?? 0;
    final draft = _draft ??= app.profile?.avatar ?? ThroneConfig.basic;
    final cart = _cartFor(draft, app.owned);
    final needed = cart.fold<int>(0, (sum, i) => sum + i.price);
    final dirty = draft != (app.profile?.avatar ?? ThroneConfig.basic);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final canAfford = needed <= balance || !app.signedIn;

    final left = <Widget>[
      _preview(draft),
      const SizedBox(height: 12),
      _summary(draft, needed, balance),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [
        _pixelButton('FLUSH', Palette.water, _flush),
        _pixelButton('LIGHT', Palette.gold, _toggleLight),
        _soundToggle(),
        _pixelButton('RESET TO FREE', Palette.of(context).surface, () => _set(ThroneConfig.basic)),
      ]),
      const SizedBox(height: 14),
      _rankPanel(points, balance),
    ];

    final right = <Widget>[
      _tabs(),
      const SizedBox(height: 12),
      ..._sections(draft, balance),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('THRONE BUILDER'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              onPressed: dirty && !_saving && canAfford ? _save : null,
              child: Text(_saving
                  ? 'SAVING…'
                  : needed == 0
                      ? 'SAVE'
                      : canAfford
                          ? 'BUY · $needed'
                          : 'NEED $needed'),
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
                _stickyPreview(draft, needed, balance),
                _tabStrip(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
                    children: [
                      ..._sections(draft, balance),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: _pixelButton(
                            'RESET TO FREE', Palette.of(context).surface, () => _set(ThroneConfig.basic)),
                      ),
                      const SizedBox(height: 16),
                      _rankPanel(points, balance),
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
  Widget _stickyPreview(ThroneConfig draft, int needed, int balance) {
    final p = Palette.of(context);
    final screen = MediaQuery.sizeOf(context);
    final height = (screen.width * 450 / 480).clamp(180.0, screen.height * 0.38);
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
          Positioned(left: 8, top: 8, child: _costTag(needed, balance)),
          Positioned(right: 8, top: 8, child: PixelTag('WALLET $balance', color: Palette.gold)),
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

  /// "ALL YOURS" / "COSTS 40" / "NEED 40" for the look on screen.
  Widget _costTag(int needed, int balance) => PixelTag(
        needed == 0 ? 'ALL YOURS' : needed <= balance ? 'COSTS $needed' : 'NEED $needed',
        color: needed == 0 ? Palette.mint : needed <= balance ? Palette.gold : Palette.lavender,
      );

  Widget _summary(ThroneConfig draft, int needed, int balance) {
    final theme = Theme.of(context);
    final p = Palette.of(context);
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _costTag(needed, balance),
              const SizedBox(height: 6),
              PixelTag('WALLET $balance', color: Palette.gold),
            ],
          ),
        ],
      ),
    );
  }

  Widget _rankPanel(int points, int balance) {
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
          Text('$balance points to spend · $points earned all-time', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 4),
          Text(
            next == null ? 'Top rank. Long may you reign.' : 'Next rank: ${next.name} at ${next.points} earned',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text('Rate a bathroom +1 · Add one up to +3. Buy what you like; it\'s yours for good. '
              'Spending never lowers your rank.', style: theme.textTheme.bodySmall),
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

  List<Widget> _sections(ThroneConfig c, int balance) {
    final owned = AppScope.of(context).owned;

    Widget section(String title, Widget child, {String? aside}) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Palette.gold)),
                  ),
                  if (aside != null) PixelTag(aside, color: Palette.lavender),
                ],
              ),
              const SizedBox(height: 10),
              child,
            ],
          ),
        );

    /// Tag, colour and dimming for one item in this look.
    ({String tag, Color color, bool forSale}) status(String key, String id, int cost) {
      final slot = avatarSlots[key]!;
      if (cost == 0) return (tag: 'FREE', color: Palette.mint, forSale: false);
      if (owned.contains(itemKey(slot, id))) return (tag: 'OWNED', color: Palette.mint, forSale: false);
      if (key != 'throne' && c.comesWithThrone(key, id, owned)) {
        return (tag: 'WITH THRONE', color: Palette.gold, forSale: false);
      }
      return (tag: '$cost PTS', color: cost <= balance ? Palette.gold : Palette.lavender, forSale: true);
    }

    Widget options(String key, Map<String, CatalogEntry> list, void Function(String id) pick) {
      return _OptionGrid(
        items: [
          for (final e in list.entries)
            () {
              final st = status(key, e.key, e.value.cost);
              final bundle = key == 'throne' && thrones[e.key]!.decor.isNotEmpty && st.forSale;
              return _Option(
                label: e.value.name,
                note: bundle ? '${e.value.note} · comes with its room' : e.value.note,
                selected: c.value(key) == e.key,
                tag: st.tag,
                tagColor: st.color,
                dim: st.forSale && e.value.cost > balance,
                onTap: () => pick(e.key),
              );
            }(),
        ],
      );
    }

    Widget swatches(String key) => _Swatches(
          selected: c.value(key),
          priceTag: (id) {
            final st = status(key, id, throneColors[id]!.cost);
            return st.forSale ? '${throneColors[id]!.cost}' : null;
          },
          onPick: (id) => _set(c.copyWith({key: id})),
        );

    switch (_tab) {
      case _Tab.seasonal:
        return _seasonal(c, owned, balance, section);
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
                tag: 'FREE',
                tagColor: Palette.mint,
                onTap: () => _set(c.copyWith({'accessories': true})),
              ),
              _Option(
                label: 'Accessories off',
                note: 'Just the throne',
                selected: !c.accessories,
                tag: 'FREE',
                tagColor: Palette.mint,
                onTap: () => _set(c.copyWith({'accessories': false})),
              ),
            ]),
          ),
        ];
    }
  }

  /// Limited-time drops, plus extras you own from past seasons.
  List<Widget> _seasonal(ThroneConfig c, Set<String> owned, int balance,
      Widget Function(String, Widget, {String? aside}) section) {
    final theme = Theme.of(context);
    final all = ShopCatalog.extras.value;
    final live = all.where((e) => e.onSale).toList();
    final mine = all.where((e) => !e.onSale && owned.contains(itemKey('extra', e.id))).toList();

    void toggle(ShopExtra e) {
      if (!c.wears(e.id) && c.extras.length >= maxExtras) {
        showSnack(context, 'Up to $maxExtras extras at a time. Take one off first.');
        return;
      }
      _set(c.toggleExtra(e.id));
    }

    _Option tile(ShopExtra e) {
      final have = owned.contains(itemKey('extra', e.id));
      return _Option(
        label: e.name,
        note: e.note ?? '',
        selected: c.wears(e.id),
        tag: have ? (c.wears(e.id) ? 'WEARING' : 'OWNED') : '${e.price} PTS',
        tagColor: have ? Palette.mint : e.price <= balance ? Palette.gold : Palette.lavender,
        dim: !have && e.price > balance,
        onTap: () => toggle(e),
      );
    }

    final seasons = <String, List<ShopExtra>>{};
    for (final e in live) {
      seasons.putIfAbsent(e.season ?? 'Limited time', () => []).add(e);
    }

    return [
      if (live.isEmpty)
        PixelBox(
          shadow: false,
          child: Text('No drop on right now. New seasonal extras show up here — check back soon.',
              style: theme.textTheme.bodyMedium),
        ),
      for (final entry in seasons.entries)
        section(
          entry.key,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Limited time. Buy it while it\'s here and it\'s yours for good. '
                  'Tap to try it on; wear up to $maxExtras.', style: theme.textTheme.bodySmall),
              const SizedBox(height: 10),
              _OptionGrid(items: [for (final e in entry.value) tile(e)]),
            ],
          ),
          aside: entry.value.first.endsLabel()?.toUpperCase(),
        ),
      if (mine.isNotEmpty) section('Your extras', _OptionGrid(items: [for (final e in mine) tile(e)])),
    ];
  }
}

class _Option {
  const _Option({
    required this.label,
    required this.note,
    required this.selected,
    required this.tag,
    required this.tagColor,
    this.dim = false,
    required this.onTap,
  });
  final String label;
  final String note;
  final bool selected;
  final String tag;
  final Color tagColor;

  /// For sale and more than the wallet holds.
  final bool dim;
  final VoidCallback onTap;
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
                label: '${o.label}, ${o.tag.toLowerCase()}',
                child: Material(
                  color: o.selected
                      ? Palette.gold.withValues(alpha: 0.22)
                      : o.dim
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
                                  ?.copyWith(color: o.dim ? p.muted : p.text)),
                          const SizedBox(height: 2),
                          Text(o.note, style: theme.textTheme.bodySmall),
                          const SizedBox(height: 8),
                          PixelTag(o.tag, color: o.tagColor),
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
  const _Swatches({required this.selected, required this.priceTag, required this.onPick});
  final String selected;

  /// The price to show on a colour you'd have to buy, or null if it's yours.
  final String? Function(String id) priceTag;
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
            final price = priceTag(e.key);
            final on = selected == e.key;
            return Semantics(
              button: true,
              selected: on,
              label: '${e.value.name}${price == null ? '' : ' ($price points)'}',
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
                    child: price != null
                        ? Container(
                            width: double.infinity,
                            height: double.infinity,
                            color: const Color(0x8C12131F),
                            alignment: Alignment.bottomCenter,
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(price,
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

/// "Buy these and wear them?" with the total and what's left after.
class _CheckoutDialog extends StatelessWidget {
  const _CheckoutDialog({required this.items, required this.balance});
  final List<CartItem> items;
  final int balance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = items.fold<int>(0, (sum, i) => sum + i.price);
    final left = balance - total;
    final hasThrone = items.any((i) => i.slot == 'throne');
    return AlertDialog(
      title: const Text('THRONE SHOP'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Buy and wear:', style: theme.textTheme.bodyMedium),
            const SizedBox(height: 8),
            for (final i in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Expanded(child: Text(i.name, style: theme.textTheme.bodyLarge)),
                  Text('${i.price}', style: const TextStyle(fontFamily: pixelDisplay, fontSize: 10)),
                ]),
              ),
            const Divider(height: 20),
            Row(children: [
              Expanded(child: Text('Total', style: theme.textTheme.titleSmall)),
              Text('$total PTS', style: const TextStyle(fontFamily: pixelDisplay, fontSize: 11)),
            ]),
            const SizedBox(height: 4),
            Text(
              left >= 0 ? 'Wallet after: $left points' : 'You need ${-left} more points.',
              style: theme.textTheme.bodySmall?.copyWith(color: left >= 0 ? null : theme.colorScheme.error),
            ),
            if (hasThrone) ...[
              const SizedBox(height: 6),
              Text('A throne comes with its matching room (floor, walls, art and colours).',
                  style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 6),
            Text('Yours for good. Spending doesn\'t lower your rank.', style: theme.textTheme.bodySmall),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('NOT NOW')),
        FilledButton(
          onPressed: left >= 0 ? () => Navigator.pop(context, true) : null,
          child: Text('BUY · $total'),
        ),
      ],
    );
  }
}
