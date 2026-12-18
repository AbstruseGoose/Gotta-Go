import 'package:flutter_test/flutter_test.dart';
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
}
