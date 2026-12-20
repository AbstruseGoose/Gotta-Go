/// Seasonal extras sold in the Throne Shop.
///
/// They live in `catalog_items` (slot 'extra') with a sale window and the
/// URL of a full-size (480×450) pixel layer, so a new drop needs no app
/// update: add the rows and the art, and every app shows it.
library;

import 'package:flutter/foundation.dart';

import '../data/repository.dart';

class ShopExtra {
  const ShopExtra({
    required this.id,
    required this.name,
    required this.price,
    required this.layer,
    required this.artUrl,
    this.note,
    this.season,
    this.from,
    this.until,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final String? note;
  final int price;

  /// 'back' = behind the throne, 'front' = over everything.
  final String layer;
  final String artUrl;
  final String? season;
  final DateTime? from;
  final DateTime? until;
  final int sortOrder;

  bool get front => layer == 'front';

  bool onSaleAt(DateTime now) =>
      (from == null || !from!.isAfter(now)) && (until == null || until!.isAfter(now));
  bool get onSale => onSaleAt(DateTime.now());
  bool get comingSoon => from != null && from!.isAfter(DateTime.now());

  /// "Ends in 3 days" style label, or null when it doesn't end.
  String? endsLabel([DateTime? now]) {
    if (until == null) return null;
    final left = until!.difference(now ?? DateTime.now());
    if (left.isNegative) return 'Ended';
    if (left.inDays >= 2) return 'Ends in ${left.inDays} days';
    if (left.inHours >= 2) return 'Ends in ${left.inHours} hours';
    return 'Ends soon';
  }

  factory ShopExtra.fromJson(Map<String, dynamic> j) => ShopExtra(
        id: j['id'] as String,
        name: j['name'] as String,
        note: j['note'] as String?,
        price: (j['price'] as num?)?.toInt() ?? 0,
        layer: (j['layer'] as String?) ?? 'back',
        artUrl: j['art_url'] as String,
        season: j['season'] as String?,
        from: DateTime.tryParse((j['available_from'] as String?) ?? ''),
        until: DateTime.tryParse((j['available_until'] as String?) ?? ''),
        sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
      );
}

/// The extras catalogue, loaded once at start and refreshed by the shop.
class ShopCatalog {
  static final extras = ValueNotifier<List<ShopExtra>>(const []);

  static ShopExtra? byId(String id) {
    for (final e in extras.value) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// For [ThroneConfig.cart].
  static ({String name, int price})? lookup(String id) {
    final e = byId(id);
    return e == null ? null : (name: e.name, price: e.price);
  }

  static Future<void>? _loading;

  static Future<void> load({bool force = false}) {
    if (force) _loading = null;
    return _loading ??= _load();
  }

  static Future<void> _load() async {
    try {
      extras.value = await Repository.shopExtras();
    } catch (e) {
      debugPrint('shop catalogue failed: $e');
      _loading = null;
    }
  }
}
