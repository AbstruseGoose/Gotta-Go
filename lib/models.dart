// Enum names mirror the Postgres enum values exactly.
// ignore_for_file: constant_identifier_names

import 'package:latlong2/latlong.dart';

double? _d(dynamic v) => v == null ? null : (v as num).toDouble();
int? _i(dynamic v) => v == null ? null : (v as num).toInt();
DateTime? _t(dynamic v) => v == null ? null : DateTime.parse(v as String);

enum UserRole {
  user('User'),
  trusted('Trusted contributor'),
  moderator('Moderator'),
  admin('Admin');

  const UserRole(this.label);
  final String label;

  static UserRole parse(String? s) =>
      UserRole.values.firstWhere((r) => r.name == s, orElse: () => UserRole.user);

  bool get isTrusted => index >= UserRole.trusted.index;
  bool get isStaff => index >= UserRole.moderator.index;
  bool get isAdmin => this == UserRole.admin;
}

enum PlaceType {
  business('Business'),
  restaurant('Restaurant / café'),
  gas_station('Gas station'),
  store('Store'),
  park('Park'),
  public_building('Public building'),
  transit('Transit station'),
  rest_area('Rest area'),
  portable('Portable toilet'),
  other('Other');

  const PlaceType(this.label);
  final String label;

  static PlaceType parse(String? s) =>
      PlaceType.values.firstWhere((p) => p.name == s, orElse: () => PlaceType.other);
}

enum AccessType {
  public('Walk right in'),
  customers_only('Customers only'),
  ask_for_key('Ask for key'),
  code('Door code');

  const AccessType(this.label);
  final String label;

  static AccessType parse(String? s) =>
      AccessType.values.firstWhere((a) => a.name == s, orElse: () => AccessType.public);
}

enum BathroomStatus {
  active,
  pending,
  hidden,
  closed;

  static BathroomStatus parse(String? s) =>
      BathroomStatus.values.firstWhere((x) => x.name == s, orElse: () => BathroomStatus.active);
}

/// Rating categories, in display order. `key` matches the review column,
/// `avgKey` the aggregate column on bathrooms.
enum RatingCategory {
  overall('Overall', 'overall'),
  cleanliness('Cleanliness', 'cleanliness'),
  smell('Smell', 'smell'),
  safety('Safety', 'safety'),
  supplies('Supplies', 'supplies'),
  accessibility('Accessibility', 'accessibility'),
  crowding('Not crowded', 'crowding');

  const RatingCategory(this.label, this.key);
  final String label;
  final String key;
  String get avgKey => 'avg_$key';
}

enum Amenity {
  wheelchair_accessible('Wheelchair accessible'),
  changing_table('Changing table'),
  gender_neutral('Gender neutral'),
  family_room('Family room'),
  single_stall('Single stall'),
  menstrual_products('Menstrual products'),
  shower('Shower');

  const Amenity(this.label);
  final String label;
}

class Bathroom {
  Bathroom({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.description,
    this.address,
    this.locationSource = 'gps',
    this.placeType = PlaceType.other,
    this.access = AccessType.public,
    this.accessCode,
    this.isFree = true,
    this.open24h = false,
    this.hours,
    this.amenities = const {},
    this.reviewCount = 0,
    this.averages = const {},
    this.lastReviewedAt,
    this.status = BathroomStatus.active,
    this.createdBy,
    this.createdAt,
  });

  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final String? description;
  final String? address;
  final String locationSource;
  final PlaceType placeType;
  final AccessType access;
  final String? accessCode;
  final bool isFree;
  final bool open24h;
  final String? hours;
  final Set<Amenity> amenities;
  final int reviewCount;
  final Map<RatingCategory, double> averages;
  final DateTime? lastReviewedAt;
  final BathroomStatus status;
  final String? createdBy;
  final DateTime? createdAt;

  LatLng get point => LatLng(latitude, longitude);
  double? get overall => averages[RatingCategory.overall];
  bool has(Amenity a) => amenities.contains(a);

  factory Bathroom.fromJson(Map<String, dynamic> j) {
    final avgs = <RatingCategory, double>{};
    for (final c in RatingCategory.values) {
      final v = _d(j[c.avgKey]);
      if (v != null) avgs[c] = v;
    }
    return Bathroom(
      id: j['id'] as String,
      name: j['name'] as String,
      latitude: _d(j['latitude'])!,
      longitude: _d(j['longitude'])!,
      description: j['description'] as String?,
      address: j['address'] as String?,
      locationSource: (j['location_source'] as String?) ?? 'gps',
      placeType: PlaceType.parse(j['place_type'] as String?),
      access: AccessType.parse(j['access'] as String?),
      accessCode: j['access_code'] as String?,
      isFree: (j['is_free'] as bool?) ?? true,
      open24h: (j['open_24h'] as bool?) ?? false,
      hours: j['hours'] as String?,
      amenities: {
        for (final a in Amenity.values)
          if (j[a.name] == true) a,
      },
      reviewCount: _i(j['review_count']) ?? 0,
      averages: avgs,
      lastReviewedAt: _t(j['last_reviewed_at']),
      status: BathroomStatus.parse(j['status'] as String?),
      createdBy: j['created_by'] as String?,
      createdAt: _t(j['created_at']),
    );
  }

  /// Fields a user can write. Aggregates/ownership are set by the database.
  Map<String, dynamic> toWritableJson() => {
        'name': name,
        'description': _blankToNull(description),
        'address': _blankToNull(address),
        'latitude': latitude,
        'longitude': longitude,
        'location_source': locationSource,
        'place_type': placeType.name,
        'access': access.name,
        'access_code': access == AccessType.code ? _blankToNull(accessCode) : null,
        'is_free': isFree,
        'open_24h': open24h,
        'hours': open24h ? null : _blankToNull(hours),
        for (final a in Amenity.values) a.name: amenities.contains(a),
      };
}

String? _blankToNull(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();

class Review {
  Review({
    required this.id,
    required this.bathroomId,
    required this.userId,
    required this.ratings,
    this.comment,
    this.isHidden = false,
    this.authorName,
    this.createdAt,
  });

  final String id;
  final String bathroomId;
  final String userId;
  final Map<RatingCategory, int> ratings;
  final String? comment;
  final bool isHidden;
  final String? authorName;
  final DateTime? createdAt;

  int get overall => ratings[RatingCategory.overall] ?? 0;

  factory Review.fromJson(Map<String, dynamic> j) => Review(
        id: j['id'] as String,
        bathroomId: j['bathroom_id'] as String,
        userId: j['user_id'] as String,
        ratings: {
          for (final c in RatingCategory.values)
            if (j[c.key] != null) c: _i(j[c.key])!,
        },
        comment: j['comment'] as String?,
        isHidden: (j['is_hidden'] as bool?) ?? false,
        authorName: (j['profiles'] as Map<String, dynamic>?)?['display_name'] as String?,
        createdAt: _t(j['created_at']),
      );
}

class Photo {
  Photo({
    required this.id,
    required this.bathroomId,
    required this.userId,
    required this.storagePath,
    required this.url,
    this.caption,
    this.isHidden = false,
  });

  final String id;
  final String bathroomId;
  final String userId;
  final String storagePath;
  final String url;
  final String? caption;
  final bool isHidden;
}

class Profile {
  Profile({
    required this.id,
    this.displayName,
    this.role = UserRole.user,
    this.contributionCount = 0,
    this.createdAt,
  });

  final String id;
  final String? displayName;
  final UserRole role;
  final int contributionCount;
  final DateTime? createdAt;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        displayName: j['display_name'] as String?,
        role: UserRole.parse(j['role'] as String?),
        contributionCount: _i(j['contribution_count']) ?? 0,
        createdAt: _t(j['created_at']),
      );
}

enum ReportReason {
  closed('Permanently closed'),
  wrong_location('Pin is in the wrong place'),
  wrong_info('Details are wrong'),
  duplicate('Duplicate listing'),
  inappropriate('Inappropriate content'),
  unsafe('Unsafe'),
  other('Something else');

  const ReportReason(this.label);
  final String label;

  static ReportReason parse(String? s) =>
      ReportReason.values.firstWhere((r) => r.name == s, orElse: () => ReportReason.other);
}

class Report {
  Report({
    required this.id,
    required this.reason,
    this.details,
    this.bathroomId,
    this.bathroomName,
    this.reviewId,
    this.reviewText,
    this.photoId,
    this.status = 'open',
    this.createdAt,
  });

  final String id;
  final ReportReason reason;
  final String? details;
  final String? bathroomId;
  final String? bathroomName;
  final String? reviewId;
  final String? reviewText;
  final String? photoId;
  final String status;
  final DateTime? createdAt;

  factory Report.fromJson(Map<String, dynamic> j) => Report(
        id: j['id'] as String,
        reason: ReportReason.parse(j['reason'] as String?),
        details: j['details'] as String?,
        bathroomId: j['bathroom_id'] as String?,
        bathroomName: (j['bathrooms'] as Map<String, dynamic>?)?['name'] as String?,
        reviewId: j['review_id'] as String?,
        reviewText: (j['reviews'] as Map<String, dynamic>?)?['comment'] as String?,
        photoId: j['photo_id'] as String?,
        status: (j['status'] as String?) ?? 'open',
        createdAt: _t(j['created_at']),
      );
}
