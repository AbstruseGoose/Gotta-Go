import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../avatar/shop.dart';
import '../avatar/throne.dart';
import '../config.dart';
import '../models.dart';
import '../util/photo_meta.dart';

SupabaseClient get db => Supabase.instance.client;

/// Every database call the app makes lives here.
class Repository {
  // ---------------------------------------------------------------- bathrooms

  static Future<List<Bathroom>> bathroomsInView({
    required double south,
    required double west,
    required double north,
    required double east,
  }) async {
    final rows = await db.rpc('bathrooms_in_view', params: {
      'min_lat': south,
      'min_lng': west,
      'max_lat': north,
      'max_lng': east,
    });
    return _bathrooms(rows);
  }

  static Future<List<Bathroom>> possibleDuplicates(double lat, double lng) async {
    final rows = await db.rpc('possible_duplicates', params: {'lat': lat, 'lng': lng});
    return _bathrooms(rows);
  }

  static Future<Bathroom?> bathroom(String id) async {
    final row = await db
        .from('bathrooms')
        .select('*, profiles!created_by($playerColumns)')
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : Bathroom.fromJson(row);
  }

  static Future<List<Bathroom>> bathroomsByIds(Iterable<String> ids) async {
    if (ids.isEmpty) return [];
    final rows = await db.from('bathrooms').select().inFilter('id', ids.toList());
    return _bathrooms(rows);
  }

  static Future<String> addBathroom(Bathroom b) async {
    final row = await db.from('bathrooms').insert(b.toWritableJson()).select('id').single();
    return row['id'] as String;
  }

  static Future<void> updateBathroom(String id, Bathroom b) async {
    await db.from('bathrooms').update(b.toWritableJson()).eq('id', id);
  }

  static Future<void> setBathroomStatus(String id, BathroomStatus status) async {
    await db.from('bathrooms').update({'status': status.name}).eq('id', id);
  }

  static Future<void> deleteBathroom(String id) async {
    await db.from('bathrooms').delete().eq('id', id);
  }

  static List<Bathroom> _bathrooms(dynamic rows) => (rows as List)
      .cast<Map<String, dynamic>>()
      .map(Bathroom.fromJson)
      .toList();

  // ------------------------------------------------------------------ reviews

  static Future<List<Review>> reviews(String bathroomId) async {
    final rows = await db
        .from('reviews')
        .select('*, profiles!user_id($playerColumns)')
        .eq('bathroom_id', bathroomId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(Review.fromJson).toList();
  }

  static Future<Review?> myReview(String bathroomId) async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return null;
    final row = await db
        .from('reviews')
        .select('*, profiles!user_id($playerColumns)')
        .eq('bathroom_id', bathroomId)
        .eq('user_id', uid)
        .maybeSingle();
    return row == null ? null : Review.fromJson(row);
  }

  /// Creates or replaces the signed-in user's review of a bathroom.
  static Future<void> saveReview({
    required String bathroomId,
    required Map<RatingCategory, int> ratings,
    String? comment,
    double? lat,
    double? lng,
  }) async {
    final uid = db.auth.currentUser!.id;
    await db.from('reviews').upsert(
      {
        'bathroom_id': bathroomId,
        'user_id': uid,
        'rated_lat': lat,
        'rated_lng': lng,
        for (final c in RatingCategory.values) c.key: ratings[c],
        'comment': (comment == null || comment.trim().isEmpty) ? null : comment.trim(),
      },
      onConflict: 'bathroom_id,user_id',
    );
  }

  static Future<void> deleteReview(String id) async {
    await db.from('reviews').delete().eq('id', id);
  }

  static Future<void> setReviewHidden(String id, bool hidden) async {
    await db.from('reviews').update({'is_hidden': hidden}).eq('id', id);
  }

  // ------------------------------------------------------------------- photos

  static Future<List<Photo>> photos(String bathroomId) async {
    final rows = await db
        .from('photos')
        .select('*, profiles!user_id($playerColumns)')
        .eq('bathroom_id', bathroomId)
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map((j) {
      final path = j['storage_path'] as String;
      return Photo(
        id: j['id'] as String,
        bathroomId: j['bathroom_id'] as String,
        userId: j['user_id'] as String,
        storagePath: path,
        url: db.storage.from(AppConfig.photoBucket).getPublicUrl(path),
        caption: j['caption'] as String?,
        isHidden: (j['is_hidden'] as bool?) ?? false,
        uploader: Player.fromEmbed(j['profiles']),
        takenAt: DateTime.tryParse((j['taken_at'] as String?) ?? ''),
        createdAt: DateTime.tryParse((j['created_at'] as String?) ?? ''),
        camera: j['camera'] as String?,
      );
    }).toList();
  }

  static Future<void> uploadPhoto({
    required String bathroomId,
    required Uint8List bytes,
    required String extension,
    String? caption,
    PhotoMeta? meta,
  }) async {
    final uid = db.auth.currentUser!.id;
    final ext = extension.toLowerCase().replaceAll('.', '');
    final safeExt = const {'jpg', 'jpeg', 'png', 'webp', 'heic'}.contains(ext) ? ext : 'jpg';
    final path = '$uid/$bathroomId/${DateTime.now().microsecondsSinceEpoch}_${_seq++}.$safeExt';
    await db.storage.from(AppConfig.photoBucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: _mime(safeExt), upsert: false),
        );
    await db.from('photos').insert({
      'bathroom_id': bathroomId,
      'storage_path': path,
      'caption': caption,
      ...?meta?.toRow(),
    });
  }

  static int _seq = 0;

  static String _mime(String ext) => switch (ext) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'heic' => 'image/heic',
        _ => 'image/jpeg',
      };

  static Future<void> setPhotoHidden(String id, bool hidden) async {
    await db.from('photos').update({'is_hidden': hidden}).eq('id', id);
  }

  static Future<void> deletePhoto(Photo p) async {
    await db.from('photos').delete().eq('id', p.id);
    await db.storage.from(AppConfig.photoBucket).remove([p.storagePath]);
  }

  // ---------------------------------------------------------------- favorites

  static Future<Set<String>> favoriteIds() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return {};
    final rows = await db.from('favorites').select('bathroom_id').eq('user_id', uid);
    return rows.map((r) => r['bathroom_id'] as String).toSet();
  }

  static Future<void> setFavorite(String bathroomId, bool favorite) async {
    final uid = db.auth.currentUser!.id;
    if (favorite) {
      await db.from('favorites').upsert({'user_id': uid, 'bathroom_id': bathroomId});
    } else {
      await db.from('favorites').delete().eq('user_id', uid).eq('bathroom_id', bathroomId);
    }
  }

  // ------------------------------------------------------------------ reports

  static Future<void> report({
    required ReportReason reason,
    String? details,
    String? bathroomId,
    String? reviewId,
    String? photoId,
    String? stallNoteId,
  }) async {
    await db.from('reports').insert({
      'stall_note_id': stallNoteId,
      'reason': reason.name,
      'details': (details == null || details.trim().isEmpty) ? null : details.trim(),
      'bathroom_id': bathroomId,
      'review_id': reviewId,
      'photo_id': photoId,
    });
  }

  // --------------------------------------------------- blocking, terms, account

  static Future<Set<String>> blockedIds() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return {};
    final rows = await db.from('user_blocks').select('blocked_id').eq('blocker_id', uid);
    return rows.map((r) => r['blocked_id'] as String).toSet();
  }

  static Future<List<Player>> blockedPlayers() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return [];
    final rows = await db
        .from('user_blocks')
        .select('blocked:profiles!blocked_id($playerColumns)')
        .eq('blocker_id', uid)
        .order('created_at', ascending: false);
    return rows.map((r) => Player.fromEmbed(r['blocked'])).whereType<Player>().toList();
  }

  static Future<void> block(String userId) async {
    await db.from('user_blocks').upsert({'blocked_id': userId}, onConflict: 'blocker_id,blocked_id');
  }

  static Future<void> unblock(String userId) async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return;
    await db.from('user_blocks').delete().eq('blocker_id', uid).eq('blocked_id', userId);
  }

  static Future<void> acceptTerms(int version) => db.rpc('accept_terms', params: {'p_version': version});

  /// Deletes the signed-in account: photo files first (storage), then the
  /// account and everything tied to it. Bathrooms they added stay, unlinked.
  static Future<void> deleteMyAccount() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) throw Exception('Sign in first');
    final rows = await db.from('photos').select('storage_path').eq('user_id', uid);
    final paths = rows.map((r) => r['storage_path'] as String).toList();
    for (var i = 0; i < paths.length; i += 100) {
      final chunk = paths.sublist(i, (i + 100).clamp(0, paths.length));
      try {
        await db.storage.from(AppConfig.photoBucket).remove(chunk);
      } catch (e) {
        debugPrint('photo file cleanup failed: $e');
      }
    }
    await db.rpc('delete_my_account');
    await db.auth.signOut();
  }

  // ------------------------------------------------------------- check-ins

  static Future<Visits> visits(String bathroomId) async {
    final rows = await db.rpc('bathroom_visits', params: {'p_bathroom': bathroomId});
    final list = rows as List;
    return list.isEmpty ? const Visits() : Visits.fromJson(list.first as Map<String, dynamic>);
  }

  static Future<void> checkIn(String bathroomId, {double? lat, double? lng}) =>
      db.rpc('check_in', params: {'p_bathroom': bathroomId, 'p_lat': lat, 'p_lng': lng});

  // -------------------------------------------------- writing on the stall

  static Future<List<StallNote>> stallNotes(String bathroomId) async {
    final rows = await db
        .from('stall_notes')
        .select('*, profiles!user_id($playerColumns)')
        .eq('bathroom_id', bathroomId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(StallNote.fromJson).toList();
  }

  static Future<void> writeOnStall(String bathroomId, String body, int ink) async {
    await db.from('stall_notes').insert({'bathroom_id': bathroomId, 'body': body.trim(), 'ink': ink});
  }

  static Future<void> deleteStallNote(String id) async {
    await db.from('stall_notes').delete().eq('id', id);
  }

  static Future<void> setStallNoteHidden(String id, bool hidden) async {
    await db.from('stall_notes').update({'is_hidden': hidden}).eq('id', id);
  }

  // ---------------------------------------------------------- moderation pool

  static const _queueColumns = '*, '
      'bathroom:bathrooms(name, address, location_source, adder:profiles!created_by($playerColumns)), '
      'report:reports(*, bathrooms(name), reviews(comment), stall_notes(body), reporter:profiles!reporter_id(username)), '
      'claimer:profiles!claimed_by(username)';

  /// Everything not finished yet (open, and claimed by anyone).
  static Future<List<QueueItem>> modQueue() async {
    final rows = await db
        .from('mod_queue')
        .select(_queueColumns)
        .neq('status', 'done')
        .order('created_at', ascending: true)
        .limit(300);
    return rows.map(QueueItem.fromJson).toList();
  }

  /// Take an item. Throws "<name> already has this one" if someone beat you.
  static Future<void> claimQueueItem(int id) => db.rpc('claim_queue_item', params: {'p_id': id});

  static Future<void> releaseQueueItem(int id) => db.rpc('release_queue_item', params: {'p_id': id});

  /// 'verify' / 'hide' for new bathrooms; 'resolve' / 'dismiss' / 'hide' for reports.
  static Future<void> finishQueueItem(int id, String action) =>
      db.rpc('finish_queue_item', params: {'p_id': id, 'p_action': action});

  /// Calls [onChange] whenever anyone claims, releases or finishes an item.
  static int _channels = 0;

  static RealtimeChannel watchModQueue(void Function() onChange) => db
      .channel('mod_queue_${_channels++}')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'mod_queue',
        callback: (_) => onChange(),
      )
      .subscribe();

  static Future<void> unwatch(RealtimeChannel channel) => db.removeChannel(channel);

  static Future<List<Report>> openReports() async {
    final rows = await db
        .from('reports')
        .select('*, bathrooms(name), reviews(comment)')
        .eq('status', 'open')
        .order('created_at', ascending: true)
        .limit(200);
    return rows.map(Report.fromJson).toList();
  }

  static Future<void> closeReport(String id, {required bool resolved}) async {
    await db.from('reports').update({'status': resolved ? 'resolved' : 'dismissed'}).eq('id', id);
  }

  // ----------------------------------------------------------------- profiles

  static Future<Profile?> myProfile() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return null;
    final row = await db.from('profiles').select().eq('id', uid).maybeSingle();
    return row == null ? null : Profile.fromJson(row);
  }

  static Future<void> updateUsername(String name) async {
    final uid = db.auth.currentUser!.id;
    await db.from('profiles').update({'username': name.trim()}).eq('id', uid);
  }

  static Future<bool> usernameAvailable(String name) async {
    final ok = await db.rpc('username_available', params: {'name': name.trim()});
    return ok == true;
  }

  static Future<List<Profile>> searchProfiles(String query) async {
    var q = db.from('profiles').select();
    if (query.trim().isNotEmpty) {
      q = q.ilike('username', '%${query.trim()}%');
    }
    final rows = await q.order('contribution_count', ascending: false).limit(50);
    return rows.map(Profile.fromJson).toList();
  }

  static Future<void> grantPoints(String userId, int amount, String? note) async {
    await db.rpc('grant_points', params: {'target': userId, 'amount': amount, 'note': note});
  }

  // ------------------------------------------------------------------ players

  static Future<void> saveAvatar(ThroneConfig avatar) async {
    final uid = db.auth.currentUser!.id;
    await db.from('profiles').update({'avatar': avatar.toJson()}).eq('id', uid);
  }

  // --------------------------------------------------------------------- shop

  static Future<List<ShopExtra>> shopExtras() async {
    final rows = await db
        .from('catalog_items')
        .select('id, name, note, price, layer, art_url, season, available_from, available_until, sort_order')
        .eq('slot', 'extra')
        .order('sort_order');
    return rows.map(ShopExtra.fromJson).toList();
  }

  /// Everything the signed-in player owns, as 'slot:id' keys.
  static Future<Set<String>> myItems() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return {};
    final rows = await db.from('user_items').select('slot, item_id').eq('user_id', uid);
    return rows.map((r) => '${r['slot']}:${r['item_id']}').toSet();
  }

  /// Buys all of [keys] ('slot:id') or none. Returns the new wallet balance.
  static Future<int> buyItems(List<String> keys) async {
    final res = await db.rpc('buy_items', params: {'p_items': keys});
    return (res as num).toInt();
  }

  static Future<List<LeaderboardEntry>> leaderboard(String period) async {
    final rows = await db.rpc('leaderboard', params: {'period': period, 'max_results': 100});
    return (rows as List).cast<Map<String, dynamic>>().map(LeaderboardEntry.fromJson).toList();
  }

  static Future<List<PointsEntry>> pointsHistory() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return [];
    final rows = await db
        .from('point_events')
        .select()
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .limit(60);
    return rows.map(PointsEntry.fromJson).toList();
  }

  // ------------------------------------------------------------ helpful votes

  static Future<Set<String>> myHelpfulVotes(Iterable<String> reviewIds) async {
    final uid = db.auth.currentUser?.id;
    if (uid == null || reviewIds.isEmpty) return {};
    final rows = await db
        .from('review_votes')
        .select('review_id')
        .eq('user_id', uid)
        .inFilter('review_id', reviewIds.toList());
    return rows.map((r) => r['review_id'] as String).toSet();
  }

  static Future<void> setHelpful(String reviewId, bool helpful) async {
    final uid = db.auth.currentUser!.id;
    if (helpful) {
      await db.from('review_votes').insert({'review_id': reviewId, 'user_id': uid});
    } else {
      await db.from('review_votes').delete().eq('review_id', reviewId).eq('user_id', uid);
    }
  }

  static Future<void> verifyBathroom(String id) async {
    await db.rpc('verify_bathroom', params: {'p_bathroom': id});
  }

  static Future<void> setUserRole(String userId, UserRole role) async {
    await db.rpc('set_user_role', params: {'target': userId, 'new_role': role.name});
  }
}
