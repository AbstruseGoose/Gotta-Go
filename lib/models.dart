// Enum names mirror the Postgres enum values exactly.
// ignore_for_file: constant_identifier_names

import 'package:latlong2/latlong.dart';

import 'avatar/throne.dart';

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
    this.verifiedAt,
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
  final DateTime? verifiedAt;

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
      verifiedAt: _t(j['verified_at']),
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
    this.helpfulCount = 0,
  });

  final String id;
  final String bathroomId;
  final String userId;
  final int helpfulCount;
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
        helpfulCount: _i(j['helpful_count']) ?? 0,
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
    this.takenAt,
    this.createdAt,
    this.camera,
  });

  final String id;
  final String bathroomId;
  final String userId;
  final String storagePath;
  final String url;
  final Player? uploader;
  final String? caption;
  final bool isHidden;

  /// When the picture was taken (from the photo itself), if it said.
  final DateTime? takenAt;

  /// When it was uploaded.
  final DateTime? createdAt;
  final String? camera;

  /// The date to show: taken, else uploaded.
  DateTime? get date => takenAt ?? createdAt;
}

/// The visit tally on a bathroom page.
class Visits {
  const Visits({this.visits = 0, this.visitors = 0, this.mine = 0, this.myLast, this.lastVisit});
  final int visits;
  final int visitors;
  final int mine;
  final DateTime? myLast;
  final DateTime? lastVisit;

  factory Visits.fromJson(Map<String, dynamic> j) => Visits(
        visits: _i(j['visits']) ?? 0,
        visitors: _i(j['visitors']) ?? 0,
        mine: _i(j['mine']) ?? 0,
        myLast: _t(j['my_last']),
        lastVisit: _t(j['last_visit']),
      );
}

/// A comment written on the stall wall.
class StallNote {
  const StallNote({
    required this.id,
    required this.bathroomId,
    required this.userId,
    required this.body,
    this.ink = 0,
    this.isHidden = false,
    this.author,
    this.createdAt,
  });

  final String id;
  final String bathroomId;
  final String userId;
  final String body;
  final int ink;
  final bool isHidden;
  final Player? author;
  final DateTime? createdAt;

  factory StallNote.fromJson(Map<String, dynamic> j) => StallNote(
        id: j['id'] as String,
        bathroomId: j['bathroom_id'] as String,
        userId: j['user_id'] as String,
        body: j['body'] as String,
        ink: _i(j['ink']) ?? 0,
        isHidden: (j['is_hidden'] as bool?) ?? false,
        author: Player.fromEmbed(j['profiles']),
        createdAt: _t(j['created_at']),
      );
}

/// The public face of a player: shown on every review, photo and listing.
class Player {
  const Player({
    required this.id,
    required this.username,
    this.role = UserRole.user,
    this.avatar = ThroneConfig.basic,
    this.points = 0,
  });

  final String id;
  final String username;
  final UserRole role;
  final ThroneConfig avatar;
  final int points;

  Rank get rank => rankFor(points);

  /// Reads a PostgREST-embedded `profiles(...)` object, if present.
  static Player? fromEmbed(dynamic j) {
    if (j is! Map<String, dynamic> || j['id'] == null) return null;
    return Player(
      id: j['id'] as String,
      username: (j['username'] as String?) ?? 'someone',
      role: UserRole.parse(j['role'] as String?),
      avatar: ThroneConfig.fromJson(j['avatar']),
      points: _i(j['points_total']) ?? 0,
    );
  }
}

/// Columns to embed wherever we show who posted something.
const playerColumns = 'id, username, role, avatar, points_total';

class Profile {
  Profile({
    required this.id,
    required this.username,
    this.role = UserRole.user,
    this.contributionCount = 0,
    this.points = 0,
    this.balance = 0,
    this.avatar = ThroneConfig.basic,
    this.createdAt,
    this.termsVersion = 0,
  });

  final String id;
  final String username;
  final UserRole role;
  final int contributionCount;

  /// The Terms of Use version this player accepted (0 = none yet).
  final int termsVersion;

  /// Lifetime Flush Points earned (rank). Spending doesn't lower it.
  final int points;

  /// Wallet: points to spend in the Throne Shop.
  final int balance;
  final ThroneConfig avatar;
  final DateTime? createdAt;

  Rank get rank => rankFor(points);
  Player get asPlayer => Player(id: id, username: username, role: role, avatar: avatar, points: points);

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        username: (j['username'] as String?) ?? 'someone',
        role: UserRole.parse(j['role'] as String?),
        contributionCount: _i(j['contribution_count']) ?? 0,
        points: _i(j['points_total']) ?? 0,
        balance: _i(j['points_balance']) ?? _i(j['points_total']) ?? 0,
        termsVersion: _i(j['terms_version']) ?? 0,
        avatar: ThroneConfig.fromJson(j['avatar']),
        createdAt: _t(j['created_at']),
      );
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
          avatar: ThroneConfig.fromJson(j['avatar']),
          points: _i(j['points_total']) ?? 0,
        ),
        points: _i(j['points']) ?? 0,
        rank: _i(j['rank']) ?? 0,
      );
}

/// One line of a player's Flush Points history.
class PointsEntry {
  PointsEntry({required this.points, required this.kind, required this.status, this.note, this.createdAt});
  final int points;
  final String kind;
  final String status; // pending | confirmed | revoked
  final String? note;
  final DateTime? createdAt;

  bool get pending => status == 'pending';
  bool get revoked => status == 'revoked';
  bool get spent => kind == 'spend';

  factory PointsEntry.fromJson(Map<String, dynamic> j) => PointsEntry(
        points: _i(j['points']) ?? 0,
        kind: j['kind'] as String,
        status: (j['status'] as String?) ?? 'confirmed',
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
    this.stallNoteId,
    this.stallNoteText,
    this.status = 'open',
    this.createdAt,
  });

  final String? stallNoteId;
  final String? stallNoteText;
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
        stallNoteId: j['stall_note_id'] as String?,
        stallNoteText: (j['stall_notes'] as Map<String, dynamic>?)?['body'] as String?,
        status: (j['status'] as String?) ?? 'open',
        createdAt: _t(j['created_at']),
      );
}

/// One item in the moderators' shared pool: a new bathroom to verify, or a
/// report. Whoever picks it up first claims it; it leaves everyone else's list.
class QueueItem {
  QueueItem({
    required this.id,
    required this.kind,
    required this.status,
    this.bathroomId,
    this.bathroomName,
    this.bathroomAddress,
    this.handPlaced = false,
    this.addedBy,
    this.report,
    this.reporterName,
    this.claimedBy,
    this.claimedByName,
    this.claimedAt,
    this.createdAt,
  });

  final int id;

  /// 'new_bathroom' or 'report'.
  final String kind;

  /// 'open', 'claimed' or 'done'.
  final String status;
  final String? bathroomId;
  final String? bathroomName;
  final String? bathroomAddress;
  final bool handPlaced;
  final Player? addedBy;
  final Report? report;
  final String? reporterName;
  final String? claimedBy;
  final String? claimedByName;
  final DateTime? claimedAt;
  final DateTime? createdAt;

  bool get isReport => kind == 'report';

  /// Claims lapse after 30 minutes (claim_timeout in SQL).
  bool get claimLive =>
      status == 'claimed' &&
      claimedAt != null &&
      DateTime.now().difference(claimedAt!) < const Duration(minutes: 30);

  bool claimedByMe(String? me) => claimLive && claimedBy == me;

  /// Up for grabs: open, or a claim that lapsed.
  bool get available => status == 'open' || (status == 'claimed' && !claimLive);

  factory QueueItem.fromJson(Map<String, dynamic> j) {
    final b = j['bathroom'] as Map<String, dynamic>?;
    final r = j['report'] as Map<String, dynamic>?;
    return QueueItem(
      id: (j['id'] as num).toInt(),
      kind: j['kind'] as String,
      status: j['status'] as String,
      bathroomId: j['bathroom_id'] as String?,
      bathroomName: b?['name'] as String?,
      bathroomAddress: b?['address'] as String?,
      handPlaced: b?['location_source'] == 'manual',
      addedBy: Player.fromEmbed(b?['adder']),
      report: r == null ? null : Report.fromJson(r),
      reporterName: (r?['reporter'] as Map<String, dynamic>?)?['username'] as String?,
      claimedBy: j['claimed_by'] as String?,
      claimedByName: (j['claimer'] as Map<String, dynamic>?)?['username'] as String?,
      claimedAt: _t(j['claimed_at']),
      createdAt: _t(j['created_at']),
    );
  }
}
