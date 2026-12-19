import 'package:flutter_test/flutter_test.dart';
import 'package:gotta_go/avatar/throne.dart';
import 'package:gotta_go/avatar/throne_view.dart';
import 'package:gotta_go/models.dart';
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

  test('throne config: bundles, min points and fallbacks', () {
    expect(ThroneConfig.basic.minPoints, 0);
    final fifties = ThroneConfig.basic.withThrone('fifties');
    expect(fifties.throneColor, 'flamingo'); // costs 50 alone, bundled at 40
    expect(fifties.minPoints, 40);
    expect(fifties.copyWith({'walls': 'damask'}).minPoints, 50);
    final space = ThroneConfig.basic.withThrone('space');
    expect(space.minPoints, 150);
    // Pattern colour doesn't count on a plain floor.
    expect(ThroneConfig.basic.copyWith({'floorAccent': 'neon'}).minPoints, 0);
    expect(ThroneConfig.basic.copyWith({'floor': 'checker', 'floorAccent': 'neon'}).minPoints, 100);
    // Unknown ids fall back to the basic look.
    final odd = ThroneConfig.fromJson({'throne': 'banana', 'seat': 'fuzzy'});
    expect(odd.throne, 'classic');
    expect(odd.seat, 'fuzzy');
    expect(ThroneConfig.fromJson(fifties.toJson()), fifties);
  });

  test('ranks', () {
    expect(rankFor(0).name, 'Rookie');
    expect(rankFor(24).name, 'Regular');
    expect(rankFor(150).name, 'Throne Legend');
    expect(nextRank(150), isNull);
    expect(nextRank(60)!.name, 'Royal Flush');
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
  });
}
