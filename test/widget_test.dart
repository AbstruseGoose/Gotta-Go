import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gotta_go/avatar/shop.dart';
import 'package:gotta_go/avatar/throne.dart';
import 'package:gotta_go/avatar/throne_view.dart';
import 'package:gotta_go/models.dart';
import 'package:gotta_go/util/photo_meta.dart';
import 'package:gotta_go/util/updates.dart';
import 'package:gotta_go/util/format.dart';

void main() {
  test('distances read naturally in US units', () {
    expect(formatDistance(30), '98 ft');
    expect(formatDistance(1609.344), '1.0 mi');
    expect(formatDistance(40000), '25 mi');
  });

  test('bathroom JSON round-trips the writable fields', () {
    final b = Bathroom.fromJson({
      'id': 'x',
      'name': 'Test Stop',
      'latitude': 36.1,
      'longitude': -84.1,
      'place_type': 'gas_station',
      'access': 'code',
      'access_code': '1234',
      'changing_table': true,
      'avg_overall': 4.25,
      'review_count': 3,
    });
    expect(b.placeType, PlaceType.gas_station);
    expect(b.has(Amenity.changing_table), isTrue);
    expect(b.overall, 4.25);
    final json = b.toWritableJson();
    expect(json['access_code'], '1234');
    expect(json['changing_table'], true);
    expect(json.containsKey('avg_overall'), isFalse);
  });

  test('throne shop cart: free items, ownership and throne bundles', () {
    expect(ThroneConfig.basic.cart({}), isEmpty);
    final fifties = ThroneConfig.basic.withThrone('fifties');
    expect(fifties.throneColor, 'flamingo');
    // Buying the throne brings its room: only the throne is charged.
    final c1 = fifties.cart({});
    expect(c1.map((i) => i.key), ['throne:fifties']);
    expect(c1.single.price, 40);
    // Swap the bundled walls for damask: that's extra.
    final c2 = fifties.copyWith({'walls': 'damask'}).cart({});
    expect(c2.map((i) => i.key).toSet(), {'throne:fifties', 'walls:damask'});
    // Once owned, nothing to pay.
    expect(fifties.cart({'throne:fifties', 'floor:checker', 'walls:subway', 'art:clock', 'color:flamingo',
        'color:noir', 'color:blush'}), isEmpty);
    // Pattern colour doesn't count on a plain floor; does on checker.
    expect(ThroneConfig.basic.copyWith({'floorAccent': 'neon'}).cart({}), isEmpty);
    expect(ThroneConfig.basic.copyWith({'floor': 'checker', 'floorAccent': 'neon'}).cart({}).length, 2);
    // The same colour twice is one item.
    expect(ThroneConfig.basic.copyWith({'throneColor': 'gold', 'seatColor': 'gold'}).cart({}).length, 1);
    // Extras come from the shop catalogue.
    final withTree = ThroneConfig.basic.toggleExtra('w26_tree');
    expect(withTree.cart({}, extra: (id) => (name: 'Little Tree', price: 60)).single.price, 60);
    expect(withTree.cart({'extra:w26_tree'}, extra: (id) => (name: 'Little Tree', price: 60)), isEmpty);
    expect(withTree.toggleExtra('w26_tree').extras, isEmpty);
    // Unknown ids fall back to the basic look; extras survive a round trip.
    final odd = ThroneConfig.fromJson({'throne': 'banana', 'seat': 'fuzzy', 'extras': ['a', 'a', 'b', 'c', 'd']});
    expect(odd.throne, 'classic');
    expect(odd.seat, 'fuzzy');
    expect(odd.extras, ['a', 'b', 'c']);
    expect(ThroneConfig.fromJson(withTree.toJson()), withTree);
  });

  test('accessories: styles, colours and older looks', () {
    // The free starting look: spare rolls, no mat, no plunger.
    expect([ThroneConfig.basic.paper, ThroneConfig.basic.mat, ThroneConfig.basic.plunger], ['stack', 'none', 'none']);
    expect(ThroneConfig.basic.cart({}), isEmpty);
    expect(ThroneConfig.basic.copyWith({'plunger': 'classic'}).cart({}).single.price, 10);
    // Older looks keep their holder, contour mat and plunger.
    final legacy = ThroneConfig.fromJson({'throne': 'classic'});
    expect([legacy.paper, legacy.mat, legacy.plunger], ['holder', 'contour', 'classic']);
    final shag = ThroneConfig.basic.copyWith({'mat': 'shag', 'matColor': 'gold'});
    expect(shag.cart({}).map((i) => i.key).toSet(), {'mat:shag', 'color:gold'});
    // A colour for a switched-off accessory costs nothing.
    expect(ThroneConfig.basic.copyWith({'plunger': 'none', 'plungerColor': 'gold'}).cart({}), isEmpty);
    // Looks saved with "accessories off" hide all three.
    final old = ThroneConfig.fromJson({'throne': 'classic', 'accessories': false});
    expect([old.paper, old.mat, old.plunger], ['none', 'none', 'none']);
    expect(old.accessories, isFalse);
    expect(ThroneConfig.fromJson({'throne': 'classic', 'accessories': true}).mat, 'contour');
    expect(ThroneConfig.fromJson(shag.toJson()), shag);
  });

  test('ranks follow lifetime points', () {
    expect(rankFor(0).name, 'Rookie');
    expect(rankFor(24).name, 'Regular');
    expect(rankFor(750).name, 'Throne Legend');
    expect(rankFor(5000).name, 'Golden Plunger');
    expect(nextRank(1500), isNull);
    expect(nextRank(60)!.name, 'Connoisseur');
  });

  test('seasonal extra sale window', () {
    final e = ShopExtra(
      id: 'x', name: 'X', price: 30, layer: 'back', artUrl: 'u',
      from: DateTime.utc(2026, 12, 19), until: DateTime.utc(2027, 1, 7),
    );
    expect(e.onSaleAt(DateTime.utc(2026, 12, 25)), isTrue);
    expect(e.onSaleAt(DateTime.utc(2027, 1, 8)), isFalse);
    expect(e.endsLabel(DateTime.utc(2026, 12, 25)), 'Ends in 13 days');
  });

  test('every art layer the renderer needs is declared', () {
    for (final t in thrones.keys) {
      expect(ThroneArt.names, containsAll(['body_$t', 'body_mask_$t', 'det_$t']));
    }
    for (final w in walls.keys.where((w) => w != 'plain')) {
      expect(ThroneArt.names, contains('wall_$w'));
    }
    for (final a in wallArt.keys.where((a) => a != 'none')) {
      expect(ThroneArt.names, contains('art_$a'));
    }
    for (final (kind, list) in [('paper', papers), ('mat', mats), ('plunger', plungers)]) {
      for (final style in list.keys.where((k) => k != 'none')) {
        expect(ThroneArt.names, containsAll(['acc_${kind}_$style', 'acc_${kind}_${style}_mask']));
      }
    }
    for (final n in ThroneArt.names) {
      expect(File('assets/throne/$n.png').existsSync(), isTrue, reason: n);
    }
  });

  test('photo details from EXIF text', () {
    final local = parseExifDate('2026:12:20 14:03:11')!;
    expect([local.year, local.month, local.day, local.hour, local.minute], [2026, 12, 20, 14, 3]);
    final zoned = parseExifDate('2026:12:20 14:03:11', offset: '-05:00')!;
    expect(zoned.toUtc().hour, 19);
    expect(parseExifDate('0000:00:00 00:00:00'), isNull);
    expect(parseExifDate(null), isNull);
    expect(parseGpsCoordinate('[36, 7, 4521/100]', 'N')!, closeTo(36.129225, 0.0001));
    expect(parseGpsCoordinate('[84, 6, 0]', 'W')!, closeTo(-84.1, 0.0001));
    expect(parseGpsCoordinate('garbage', 'N'), isNull);
  });

  test('update check: version order and notes', () {
    expect(compareVersions('0.1.10', '0.1.9'), 1);
    expect(compareVersions('v0.1.9', '0.1.9'), 0);
    expect(compareVersions('0.1.8', '0.2.0'), -1);
    expect(compareVersions('1.0.0+12', '1.0'), 0);
    final notes = tidyNotes('## What\'s Changed\n* Pool by @AbstruseGoose in https://github.com/x/pull/6\n\n**Full Changelog**: x');
    expect(notes, '* Pool');
  });
}
