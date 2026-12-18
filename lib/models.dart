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
    this.addedBy,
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
  final Player? addedBy;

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
      addedBy: Player.fromEmbed(j['profiles']),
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
    this.author,
    this.createdAt,
  });

  final String id;
  final String bathroomId;
  final String userId;
  final Map<RatingCategory, int> ratings;
  final String? comment;
  final bool isHidden;
  final Player? author;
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
        author: Player.fromEmbed(j['profiles']),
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
    this.uploader,
  });

  final String id;
  final String bathroomId;
  final String userId;
  final String storagePath;
  final String url;
  final Player? uploader;
  final String? caption;
  final bool isHidden;
}

/// What a player's toilet avatar is wearing. Ids match public.avatar_items.
class PlayerAvatar {
  const PlayerAvatar({
    this.model = 'classic',
    this.color = 'white',
    this.addon = 'none',
    this.backdrop = 'tile',
  });

  final String model;
  final String color;
  final String addon;
  final String backdrop;

  factory PlayerAvatar.fromJson(Map<String, dynamic> j) => PlayerAvatar(
        model: (j['avatar_model'] as String?) ?? 'classic',
        color: (j['avatar_color'] as String?) ?? 'white',
        addon: (j['avatar_addon'] as String?) ?? 'none',
        backdrop: (j['avatar_backdrop'] as String?) ?? 'tile',
      );

  Map<String, dynamic> toJson() => {
        'avatar_model': model,
        'avatar_color': color,
        'avatar_addon': addon,
        'avatar_backdrop': backdrop,
      };

  String slotValue(AvatarSlot slot) => switch (slot) {
        AvatarSlot.model => model,
        AvatarSlot.color => color,
        AvatarSlot.addon => addon,
        AvatarSlot.backdrop => backdrop,
      };

  PlayerAvatar withSlot(AvatarSlot slot, String id) => PlayerAvatar(
        model: slot == AvatarSlot.model ? id : model,
        color: slot == AvatarSlot.color ? id : color,
        addon: slot == AvatarSlot.addon ? id : addon,
        backdrop: slot == AvatarSlot.backdrop ? id : backdrop,
      );

  @override
  bool operator ==(Object other) =>
      other is PlayerAvatar &&
      other.model == model &&
      other.color == color &&
      other.addon == addon &&
      other.backdrop == backdrop;

  @override
  int get hashCode => Object.hash(model, color, addon, backdrop);
}

/// The public face of a player: shown on every review, photo and listing.
class Player {
  const Player({
    required this.id,
    required this.username,
    this.role = UserRole.user,
    this.avatar = const PlayerAvatar(),
  });

  final String id;
  final String username;
  final UserRole role;
  final PlayerAvatar avatar;

  /// Reads a PostgREST-embedded `profiles(...)` object, if present.
  static Player? fromEmbed(dynamic j) {
    if (j is! Map<String, dynamic> || j['id'] == null) return null;
    return Player(
      id: j['id'] as String,
      username: (j['username'] as String?) ?? 'someone',
      role: UserRole.parse(j['role'] as String?),
      avatar: PlayerAvatar.fromJson(j),
    );
  }
}

/// Columns to embed wherever we show who posted something.
const playerColumns = 'id, username, role, avatar_model, avatar_color, avatar_addon, avatar_backdrop';

class Profile {
  Profile({
    required this.id,
    required this.username,
    this.role = UserRole.user,
    this.contributionCount = 0,
    this.points = 0,
    this.lifetimePoints = 0,
    this.avatar = const PlayerAvatar(),
    this.createdAt,
  });

  final String id;
  final String username;
  final UserRole role;
  final int contributionCount;
  final int points;
  final int lifetimePoints;
  final PlayerAvatar avatar;
  final DateTime? createdAt;

  Player get asPlayer => Player(id: id, username: username, role: role, avatar: avatar);

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        username: (j['username'] as String?) ?? 'someone',
        role: UserRole.parse(j['role'] as String?),
        contributionCount: _i(j['contribution_count']) ?? 0,
        points: _i(j['points']) ?? 0,
        lifetimePoints: _i(j['lifetime_points']) ?? 0,
        avatar: PlayerAvatar.fromJson(j),
        createdAt: _t(j['created_at']),
      );
}

enum AvatarSlot {
  model('Toilets'),
  color('Colors'),
  addon('Add-ons'),
  backdrop('Backdrops');

  const AvatarSlot(this.label);
  final String label;
}

enum UnlockMethod { free, points, role }

/// One entry in the avatar catalogue (public.avatar_items).
class AvatarItem {
  const AvatarItem({
    required this.id,
    required this.slot,
    required this.name,
    this.era,
    this.description,
    this.unlock = UnlockMethod.free,
    this.costPoints = 0,
    this.requiredRole,
  });

  final String id;
  final AvatarSlot slot;
  final String name;
  final String? era;
  final String? description;
  final UnlockMethod unlock;
  final int costPoints;
  final UserRole? requiredRole;

  factory AvatarItem.fromJson(Map<String, dynamic> j) => AvatarItem(
        id: j['id'] as String,
        slot: AvatarSlot.values.byName(j['slot'] as String),
        name: j['name'] as String,
        era: j['era'] as String?,
        description: j['description'] as String?,
        unlock: UnlockMethod.values.byName(j['unlock'] as String),
        costPoints: _i(j['cost_points']) ?? 0,
        requiredRole: j['required_role'] == null ? null : UserRole.parse(j['required_role'] as String),
      );

  /// Whether a player with [role] who owns [unlocked] can wear this.
  bool usableBy(UserRole role, Set<String> unlocked) => switch (unlock) {
        UnlockMethod.free => true,
        UnlockMethod.role => role.index >= requiredRole!.index,
        UnlockMethod.points => unlocked.contains(id),
      };
}

class LeaderboardEntry {
  LeaderboardEntry({required this.player, required this.points, required this.rank});
  final Player player;
  final int points;
  final int rank;

  factory LeaderboardEntry.fromJson(Map<String, dynamic> j) => LeaderboardEntry(
        player: Player(
          id: j['user_id'] as String,
          username: j['username'] as String,
          role: UserRole.parse(j['role'] as String?),
          avatar: PlayerAvatar.fromJson(j),
        ),
        points: _i(j['points']) ?? 0,
        rank: _i(j['rank']) ?? 0,
      );
}

class PointsEntry {
  PointsEntry({required this.amount, required this.reason, this.note, this.createdAt});
  final int amount;
  final String reason;
  final String? note;
  final DateTime? createdAt;

  factory PointsEntry.fromJson(Map<String, dynamic> j) => PointsEntry(
        amount: _i(j['amount']) ?? 0,
        reason: j['reason'] as String,
        note: j['note'] as String?,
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
