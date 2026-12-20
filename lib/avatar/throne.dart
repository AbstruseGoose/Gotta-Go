/// Throne Builder catalogue and avatar config.
///
/// Mirrors the "16-bit bathroom cube avatar" design and the
/// `catalog_items` / `throne_decor` tables in
/// supabase/migrations/20261218000000_players.sql (prices: `price`, see
/// 20261220000000_wallet_shop.sql). Keep them in step. Seasonal extras are
/// not listed here: they come from the server (see shop.dart).
library;

import 'dart:ui' show Color;

Color hex(String h) => Color(int.parse('FF${h.replaceFirst('#', '')}', radix: 16));

class ThroneColor {
  const ThroneColor(this.name, this.hexCode, this.cost);
  final String name;
  final String hexCode;
  final int cost;
  Color get color => hex(hexCode);
}

class CatalogEntry {
  const CatalogEntry(this.name, this.note, this.cost);
  final String name;
  final String note;
  final int cost;
}

class ThroneModel extends CatalogEntry {
  const ThroneModel(super.name, super.note, super.cost, {required this.color, this.decor = const {}});
  final String color;

  /// Matching decor bundled with this throne: avatar key → item id.
  final Map<String, String> decor;
}

/// Status from lifetime points EARNED. Spending never lowers it.
class Rank {
  const Rank(this.points, this.name, this.motto);
  final int points;
  final String name;
  final String motto;
}

const ranks = <Rank>[
  Rank(0, 'Rookie', 'Just getting started'),
  Rank(10, 'Regular', 'Knows the good spots'),
  Rank(25, 'Scout', 'Always finds one'),
  Rank(50, 'Inspector', 'Checks every stall'),
  Rank(100, 'Connoisseur', 'Has opinions on tissue'),
  Rank(200, 'Royal Flush', 'Town favourite'),
  Rank(350, 'Porcelain Knight', 'Sworn to the seat'),
  Rank(500, 'Duke of Loo', 'Rules the region'),
  Rank(750, 'Throne Legend', 'They tell stories about you'),
  Rank(1000, 'Flush Emperor', 'Long may you reign'),
  Rank(1500, 'Golden Plunger', 'The highest honour'),
];

Rank rankFor(int points) => ranks.lastWhere((r) => points >= r.points);
Rank? nextRank(int points) {
  for (final r in ranks) {
    if (r.points > points) return r;
  }
  return null;
}

const throneColors = <String, ThroneColor>{
  'white': ThroneColor('Porcelain', '#f7f7f2', 0),
  'mint': ThroneColor('Mint', '#b8e6c9', 0),
  'blush': ThroneColor('Blush', '#f6c1cc', 0),
  'sky': ThroneColor('Sky', '#bcdcf5', 0),
  'lilac': ThroneColor('Lilac', '#d4c4ef', 0),
  'butter': ThroneColor('Butter', '#f7e6a1', 5),
  'peach': ThroneColor('Peach', '#f8cbab', 5),
  'teal': ThroneColor('Teal', '#4fb3a9', 25),
  'chrome': ThroneColor('Chrome', '#b9c2d3', 25),
  'ivory': ThroneColor('Ivory', '#efe4c8', 25),
  'noir': ThroneColor('Noir', '#3a3d52', 25),
  'walnut': ThroneColor('Walnut', '#8a5a2b', 30),
  'oak': ThroneColor('Oak', '#b0793f', 30),
  'tangerine': ThroneColor('Tangerine', '#d9772b', 30),
  'harvest': ThroneColor('Harvest Gold', '#d9a521', 30),
  'flamingo': ThroneColor('Flamingo', '#f08fb0', 50),
  'avocado': ThroneColor('Avocado', '#8a9a3b', 50),
  'forest': ThroneColor('Parlor Green', '#2f5d50', 50),
  'gold': ThroneColor('Gold', '#e8b64a', 100),
  'neon': ThroneColor('Neon', '#4af2e0', 100),
  'grape': ThroneColor('Grape', '#7b4fa0', 0),
  'cherry': ThroneColor('Cherry', '#d94a4a', 0),
};

const thrones = <String, ThroneModel>{
  'classic': ThroneModel('Classic Flush', 'Today', 0, color: 'white'),
  'fifties': ThroneModel("Starlight '57", '1950s', 40, color: 'flamingo', decor: {
    'seat': 'standard', 'seatColor': 'white', 'floor': 'checker', 'floorColor': 'white',
    'floorAccent': 'noir', 'walls': 'subway', 'wallColor': 'blush', 'trimColor': 'noir', 'wallArt': 'clock',
  }),
  'victorian': ThroneModel('Parlor Pull-Chain', '1890s', 50, color: 'ivory', decor: {
    'seat': 'wood', 'seatColor': 'oak', 'floor': 'checker', 'floorColor': 'white',
    'floorAccent': 'noir', 'walls': 'damask', 'wallColor': 'forest', 'trimColor': 'walnut', 'wallArt': 'portrait',
  }),
  'seventies': ThroneModel("Groovy '74", '1970s', 100, color: 'avocado', decor: {
    'seat': 'fuzzy', 'seatColor': 'harvest', 'floor': 'carpet', 'floorColor': 'tangerine',
    'walls': 'paneling', 'wallColor': 'walnut', 'trimColor': 'harvest', 'wallArt': 'sunburst',
  }),
  'space': ThroneModel('Orbit 3000', 'Future', 150, color: 'white', decor: {
    'seat': 'gilded', 'seatColor': 'gold', 'floor': 'grid', 'floorColor': 'noir',
    'floorAccent': 'neon', 'walls': 'metal', 'wallColor': 'chrome', 'trimColor': 'noir', 'wallArt': 'porthole',
  }),
};

const seats = <String, CatalogEntry>{
  'standard': CatalogEntry('Standard Seat', 'Any colour', 0),
  'wood': CatalogEntry('Oak Seat', 'Wood grain', 30),
  'fuzzy': CatalogEntry('Fuzzy Cover', 'Plush lid + ring', 75),
  'gilded': CatalogEntry('Gilded Seat', 'Sparkle finish', 150),
};

const floors = <String, CatalogEntry>{
  'plain': CatalogEntry('Plain', 'One colour', 0),
  'checker': CatalogEntry('Checker', 'Two-tone', 10),
  'planks': CatalogEntry('Wood Planks', 'Seams', 20),
  'tiles': CatalogEntry('Big Tile', 'Grout lines', 25),
  'diamond': CatalogEntry('Diamond', 'Two-tone', 35),
  'carpet': CatalogEntry('Shag Carpet', 'Wall to wall', 75),
  'grid': CatalogEntry('Neon Grid', 'Glow lines', 100),
};

/// Floors drawn with a second (accent) colour.
const patternedFloors = {'checker', 'planks', 'tiles', 'diamond', 'grid'};

const walls = <String, CatalogEntry>{
  'plain': CatalogEntry('Plain', 'One colour', 0),
  'stripes': CatalogEntry('Stripes', 'Pinstripe', 10),
  'dots': CatalogEntry('Dots', 'Wallpaper', 20),
  'subway': CatalogEntry('Subway Tile', 'Full height', 25),
  'paneling': CatalogEntry('Wood Paneling', 'Den style', 40),
  'damask': CatalogEntry('Damask', 'Parlor paper', 50),
  'metal': CatalogEntry('Hull Plates', 'Riveted', 100),
};

const wallArt = <String, CatalogEntry>{
  'none': CatalogEntry('None', 'Bare wall', 0),
  'gottago': CatalogEntry('Gotta Go Sign', 'House sign', 0),
  'clock': CatalogEntry('Starburst Clock', '1950s', 40),
  'portrait': CatalogEntry('Portrait', '1890s', 50),
  'sunburst': CatalogEntry('Sunburst Mirror', '1970s', 75),
  'porthole': CatalogEntry('Porthole', 'Future', 100),
};

/// Bathroom accessories: each one its own style and colour.
const papers = <String, CatalogEntry>{
  'stack': CatalogEntry('Spare Rolls', 'A little pyramid', 0),
  'holder': CatalogEntry('Paper Holder', 'Roll on a stand', 15),
  'none': CatalogEntry('No Paper', 'Living dangerously', 0),
};

const mats = <String, CatalogEntry>{
  'contour': CatalogEntry('Contour Mat', 'Hugs the base', 15),
  'round': CatalogEntry('Round Rug', 'Soft and simple', 15),
  'shag': CatalogEntry('Shag Mat', 'Deep pile', 30),
  'none': CatalogEntry('No Mat', 'Bare floor', 0),
};

const plungers = <String, CatalogEntry>{
  'classic': CatalogEntry('Plunger', 'The classic', 10),
  'bellows': CatalogEntry('Bellows Plunger', 'Heavy duty', 20),
  'none': CatalogEntry('No Plunger', 'Feeling lucky', 0),
};

/// The colour fields of a config.
const colorKeys = [
  'throneColor', 'seatColor', 'floorColor', 'floorAccent', 'wallColor', 'trimColor',
  'paperColor', 'matColor', 'plungerColor',
];

/// Avatar field → shop slot (avatar_slot in SQL).
const avatarSlots = {
  'throne': 'throne', 'seat': 'seat', 'floor': 'floor', 'walls': 'walls', 'wallArt': 'art',
  'throneColor': 'color', 'seatColor': 'color', 'floorColor': 'color', 'floorAccent': 'color',
  'wallColor': 'color', 'trimColor': 'color',
  'paper': 'paper', 'mat': 'mat', 'plunger': 'plunger',
  'paperColor': 'color', 'matColor': 'color', 'plungerColor': 'color',
};

/// Most extras worn at once.
const maxExtras = 3;

String itemKey(String slot, String id) => '$slot:$id';

/// Name and price of a built-in item.
CatalogEntry? builtInItem(String slot, String id) {
  switch (slot) {
    case 'throne':
      return thrones[id];
    case 'seat':
      return seats[id];
    case 'floor':
      return floors[id];
    case 'walls':
      return walls[id];
    case 'art':
      return wallArt[id];
    case 'paper':
      return papers[id];
    case 'mat':
      return mats[id];
    case 'plunger':
      return plungers[id];
    case 'color':
      final c = throneColors[id];
      return c == null ? null : CatalogEntry(c.name, '', c.cost);
  }
  return null;
}

/// Something in a look the player doesn't own yet.
class CartItem {
  const CartItem(this.slot, this.id, this.name, this.price);
  final String slot;
  final String id;
  final String name;
  final int price;
  String get key => itemKey(slot, id);
}

/// A seasonal extra's price and name, as far as the cart needs it.
typedef ExtraLookup = ({String name, int price})? Function(String id);

/// A player's whole look, stored as JSON on their profile.
class ThroneConfig {
  const ThroneConfig({
    this.throne = 'classic',
    this.throneColor = 'mint',
    this.seat = 'standard',
    this.seatColor = 'white',
    this.floor = 'plain',
    this.floorColor = 'sky',
    this.floorAccent = 'white',
    this.walls = 'plain',
    this.wallColor = 'lilac',
    this.trimColor = 'white',
    this.wallArt = 'gottago',
    this.paper = 'stack',
    this.paperColor = 'white',
    this.mat = 'none',
    this.matColor = 'grape',
    this.plunger = 'none',
    this.plungerColor = 'cherry',
    this.extras = const [],
  });

  /// Everyone starts here (all free items).
  static const basic = ThroneConfig();

  final String throne;
  final String throneColor;
  final String seat;
  final String seatColor;
  final String floor;
  final String floorColor;
  final String floorAccent;
  final String walls;
  final String wallColor;
  final String trimColor;
  final String wallArt;
  final String paper;
  final String paperColor;
  final String mat;
  final String matColor;
  final String plunger;
  final String plungerColor;

  /// Any accessory showing (older app versions read this).
  bool get accessories => paper != 'none' || mat != 'none' || plunger != 'none';

  /// Seasonal extras worn (ids from the shop), at most [maxExtras].
  final List<String> extras;

  Map<String, dynamic> toJson() => {
        'throne': throne,
        'throneColor': throneColor,
        'seat': seat,
        'seatColor': seatColor,
        'floor': floor,
        'floorColor': floorColor,
        'floorAccent': floorAccent,
        'walls': walls,
        'wallColor': wallColor,
        'trimColor': trimColor,
        'wallArt': wallArt,
        'paper': paper,
        'paperColor': paperColor,
        'mat': mat,
        'matColor': matColor,
        'plunger': plunger,
        'plungerColor': plungerColor,
        'accessories': accessories,
        'extras': extras,
      };

  String value(String key) => toJson()[key].toString();

  bool wears(String extraId) => extras.contains(extraId);

  /// Reads a stored config, falling back to the basic look for anything
  /// unknown (e.g. an item retired from the catalogue).
  factory ThroneConfig.fromJson(dynamic raw) {
    if (raw is! Map) return basic;
    String pick(String key, Map<String, Object> valid, String fallback) {
      final v = raw[key];
      return (v is String && valid.containsKey(v)) ? v : fallback;
    }

    const b = basic;
    // Looks saved before accessories were split had a holder, contour mat and
    // plunger (everyone who had one then owns them), or none if "off".
    final legacy = raw['paper'] == null;
    final legacyOff = legacy && raw['accessories'] == false;
    String acc(String on, String fresh) => legacyOff ? 'none' : legacy ? on : fresh;
    return ThroneConfig(
      throne: pick('throne', thrones, b.throne),
      throneColor: pick('throneColor', throneColors, b.throneColor),
      seat: pick('seat', seats, b.seat),
      seatColor: pick('seatColor', throneColors, b.seatColor),
      floor: pick('floor', floors, b.floor),
      floorColor: pick('floorColor', throneColors, b.floorColor),
      floorAccent: pick('floorAccent', throneColors, b.floorAccent),
      walls: pick('walls', ThroneConfigCatalog.walls, b.walls),
      wallColor: pick('wallColor', throneColors, b.wallColor),
      trimColor: pick('trimColor', throneColors, b.trimColor),
      wallArt: pick('wallArt', ThroneConfigCatalog.art, b.wallArt),
      // Looks saved before accessories were split: "off" hid all three.
      paper: pick('paper', papers, acc('holder', b.paper)),
      paperColor: pick('paperColor', throneColors, b.paperColor),
      mat: pick('mat', mats, acc('contour', b.mat)),
      matColor: pick('matColor', throneColors, b.matColor),
      plunger: pick('plunger', plungers, acc('classic', b.plunger)),
      plungerColor: pick('plungerColor', throneColors, b.plungerColor),
      extras: raw['extras'] is List
          ? (raw['extras'] as List).whereType<String>().toSet().take(maxExtras).toList()
          : const [],
    );
  }

  ThroneConfig copyWith(Map<String, Object> changes) {
    final j = toJson()..addAll(changes);
    return ThroneConfig.fromJson(j);
  }

  /// Picking a throne also applies its colour and matching decor.
  ThroneConfig withThrone(String id) {
    final t = thrones[id]!;
    return copyWith({'throne': id, 'throneColor': t.color, ...t.decor});
  }

  /// A colour for an accessory that's switched off doesn't show (or cost).
  bool hiddenColor(String key) =>
      (key == 'paperColor' && paper == 'none') ||
      (key == 'matColor' && mat == 'none') ||
      (key == 'plungerColor' && plunger == 'none');

  ThroneConfig toggleExtra(String id) {
    final next = wears(id) ? (extras.toList()..remove(id)) : [...extras, id];
    return copyWith({'extras': next});
  }

  /// True when [id] comes free with a throne that's being bought in this look.
  bool comesWithThrone(String key, String id, Set<String> owned) {
    final t = thrones[throne]!;
    if (t.cost == 0 || owned.contains(itemKey('throne', throne))) return false;
    return t.decor[key] == id || (key == 'throneColor' && t.color == id);
  }

  /// What this look needs that the player doesn't own (a throne brings its
  /// matching decor free). Same rules as buy_items in SQL.
  List<CartItem> cart(Set<String> owned, {ExtraLookup? extra}) {
    final out = <String, CartItem>{};
    for (final key in avatarSlots.keys) {
      if (key == 'floorAccent' && !patternedFloors.contains(floor)) continue;
      if (hiddenColor(key)) continue;
      final id = value(key);
      final slot = avatarSlots[key]!;
      final item = builtInItem(slot, id);
      if (item == null || item.cost == 0) continue;
      if (owned.contains(itemKey(slot, id)) || comesWithThrone(key, id, owned)) continue;
      out[itemKey(slot, id)] = CartItem(slot, id, item.name, item.cost);
    }
    for (final id in extras) {
      if (owned.contains(itemKey('extra', id))) continue;
      final e = extra?.call(id);
      if (e == null) continue;
      out[itemKey('extra', id)] = CartItem('extra', id, e.name, e.price);
    }
    return out.values.toList();
  }

  @override
  bool operator ==(Object other) =>
      other is ThroneConfig && other.toJson().toString() == toJson().toString();

  @override
  int get hashCode => toJson().toString().hashCode;
}

/// Name clash helpers (the config has fields called `walls` and `wallArt`).
class ThroneConfigCatalog {
  static const walls = _walls;
  static const art = _art;
}

const _walls = walls;
const _art = wallArt;
