import 'package:flutter_test/flutter_test.dart';
import 'package:gotta_go/avatar/avatar_art.dart';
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

  test('every catalogue item has art', () {
    const models = ['classic', 'outhouse', 'chamber_pot', 'pull_chain', 'deco', 'roman', 'space_age', 'golden'];
    const colors = ['white', 'sky', 'pink', 'mint', 'avocado', 'harvest_gold', 'seafoam', 'midnight'];
    const addons = ['none', 'plunger', 'tp_tower', 'rubber_duck', 'fuzzy_seat', 'hall_monitor', 'crown'];
    const backdrops = ['tile', 'night', 'truck_stop', 'spa', 'wallpaper', 'carpeted', 'throne_room'];
    for (final m in models) {
      expect(modelArt.containsKey(m), isTrue, reason: m);
      expect(modelAnchors.containsKey(m), isTrue, reason: m);
    }
    for (final c in colors) {
      expect(avatarColors.containsKey(c), isTrue, reason: c);
    }
    for (final a in addons) {
      expect(addonArt.containsKey(a) || seatAddonArt.containsKey(a) || topAddonArt.containsKey(a), isTrue,
          reason: a);
    }
    for (final b in backdrops) {
      expect(backdropArt.containsKey(b), isTrue, reason: b);
    }
    final svg = composeAvatarSvg(model: 'outhouse', color: 'avocado', addon: 'fuzzy_seat', backdrop: 'carpeted');
    expect(svg, startsWith('<svg'));
    expect(svg, isNot(contains('{{')));
  });

  test('role items need the role; point items need an unlock', () {
    const fuzzy = AvatarItem(
        id: 'fuzzy_seat', slot: AvatarSlot.addon, name: 'Fuzzy', unlock: UnlockMethod.role,
        requiredRole: UserRole.trusted);
    const outhouse = AvatarItem(
        id: 'outhouse', slot: AvatarSlot.model, name: 'Outhouse', unlock: UnlockMethod.points, costPoints: 50);
    expect(fuzzy.usableBy(UserRole.user, {}), isFalse);
    expect(fuzzy.usableBy(UserRole.trusted, {}), isTrue);
    expect(fuzzy.usableBy(UserRole.admin, {}), isTrue);
    expect(outhouse.usableBy(UserRole.admin, {}), isFalse);
    expect(outhouse.usableBy(UserRole.user, {'outhouse'}), isTrue);
  });
}
