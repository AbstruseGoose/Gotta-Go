import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../theme.dart';
import '../util/format.dart';
import 'pixel.dart';

/// Colour for a 1–5 rating: green good, amber middling, red bad, grey unrated.
Color ratingColor(double? r) {
  if (r == null) return const Color(0xFF8890B0);
  if (r >= 4) return const Color(0xFF6FD39B);
  if (r >= 3) return const Color(0xFFF2C14E);
  return const Color(0xFFEF7B7B);
}

class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.value, this.size = 16});
  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Padding(
            padding: EdgeInsets.only(right: size * 0.12),
            child: PixelStar(
              size: size,
              fill: value >= i
                  ? StarFill.full
                  : value >= i - 0.5
                      ? StarFill.half
                      : StarFill.empty,
            ),
          ),
      ],
    );
  }
}

/// Tap-to-rate 1–5 pixel stars. [value] 0 means unrated.
class StarInput extends StatelessWidget {
  const StarInput({super.key, required this.value, required this.onChanged, this.size = 30});
  final int value;
  final ValueChanged<int> onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Semantics(
            button: true,
            label: '$i star${i == 1 ? '' : 's'}',
            selected: value >= i,
            child: InkWell(
              onTap: () => onChanged(value == i ? 0 : i),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: PixelStar(size: size, fill: value >= i ? StarFill.full : StarFill.empty),
              ),
            ),
          ),
      ],
    );
  }
}

/// Square score badge, e.g. "4.3".
class ScoreBadge extends StatelessWidget {
  const ScoreBadge({super.key, required this.rating, this.large = false});
  final double? rating;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      width: large ? 64 : 46,
      height: large ? 56 : 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ratingColor(rating),
        border: Border.all(color: p.border, width: large ? 3 : 2),
        boxShadow: large ? [BoxShadow(color: p.shadow, offset: const Offset(3, 3))] : null,
      ),
      child: Text(
        formatRating(rating),
        style: TextStyle(
          fontFamily: pixelDisplay,
          color: const Color(0xFF1A1C2C),
          fontSize: large ? 15 : 11,
          height: 1.2,
        ),
      ),
    );
  }
}

/// Segmented pixel bar for one rating category.
class RatingBarRow extends StatelessWidget {
  const RatingBarRow({super.key, required this.label, required this.value});
  final String label;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(context);
    final filled = value == null ? 0 : (value! * 2).round(); // 10 segments
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 112, child: Text(label, style: theme.textTheme.bodyMedium)),
          Expanded(
            child: Container(
              height: 14,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(color: p.surfaceAlt, border: Border.all(color: p.border, width: 2)),
              child: Row(
                children: [
                  for (var i = 0; i < 10; i++)
                    Expanded(
                      child: Container(
                        margin: EdgeInsets.only(right: i == 9 ? 0 : 2),
                        color: i < filled ? ratingColor(value) : Colors.transparent,
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: 40,
            child: Text(formatRating(value), textAlign: TextAlign.right, style: theme.textTheme.labelLarge),
          ),
        ],
      ),
    );
  }
}

/// Map marker: a pixel pin coloured by rating.
class BathroomPin extends StatelessWidget {
  const BathroomPin({super.key, required this.bathroom, this.selected = false});
  final Bathroom bathroom;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final closed = bathroom.status == BathroomStatus.closed;
    return PixelPin(
      color: closed ? const Color(0xFF5B6470) : ratingColor(bathroom.overall),
      size: selected ? 46 : 36,
      blocked: closed,
    );
  }
}

class AmenityChips extends StatelessWidget {
  const AmenityChips({super.key, required this.bathroom, this.dense = false});
  final Bathroom bathroom;
  final bool dense;

  static IconData iconFor(Amenity a) => switch (a) {
        Amenity.wheelchair_accessible => Icons.accessible,
        Amenity.changing_table => Icons.baby_changing_station,
        Amenity.gender_neutral => Icons.transgender,
        Amenity.family_room => Icons.family_restroom,
        Amenity.single_stall => Icons.door_front_door_outlined,
        Amenity.menstrual_products => Icons.water_drop_outlined,
        Amenity.shower => Icons.shower_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String)>[
      (bathroom.isFree ? Icons.money_off : Icons.attach_money, bathroom.isFree ? 'Free' : 'Paid'),
      if (bathroom.open24h) (Icons.schedule, 'Open 24h'),
      for (final a in Amenity.values)
        if (bathroom.has(a)) (iconFor(a), a.label),
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (icon, label) in items)
          Chip(
            avatar: Icon(icon, size: 16),
            label: Text(label),
            visualDensity: dense ? VisualDensity.compact : VisualDensity.standard,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
      ],
    );
  }
}

class BathroomTile extends StatelessWidget {
  const BathroomTile({
    super.key,
    required this.bathroom,
    this.distanceMeters,
    this.favorite = false,
    this.onTap,
  });

  final Bathroom bathroom;
  final double? distanceMeters;
  final bool favorite;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = bathroom;
    final sub = <String>[
      if (distanceMeters != null) formatDistance(distanceMeters!),
      b.placeType.label,
      b.access.label,
      if (b.status == BathroomStatus.closed) 'Reported closed',
    ].join(' · ');
    return ListTile(
      onTap: onTap,
      leading: ScoreBadge(rating: b.overall),
      title: Row(
        children: [
          Flexible(child: Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
          if (favorite) ...[
            const SizedBox(width: 4),
            Icon(Icons.favorite, size: 16, color: theme.colorScheme.error),
          ],
        ],
      ),
      subtitle: Text(
        '$sub\n${b.reviewCount} review${b.reviewCount == 1 ? '' : 's'}'
        '${b.has(Amenity.wheelchair_accessible) ? ' · accessible' : ''}'
        '${b.has(Amenity.changing_table) ? ' · changing table' : ''}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: true,
      trailing: const Icon(Icons.chevron_right),
    );
  }
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Turns Supabase/Postgres errors into something a person can read.
String friendlyError(Object e) {
  final s = e.toString();
  for (final known in const [
    'Only trusted contributors can place pins manually',
    'Only trusted contributors can move a pin',
    'Only moderators',
    'Admins only',
    'Not enough points',
    'You already own that',
    'You haven\'t unlocked that item yet',
    'That one comes with a role',
  ]) {
    if (s.contains(known)) return '$known.';
  }
  if (s.contains('duplicate key') && s.contains('reviews')) {
    return 'You\'ve already reviewed this bathroom.';
  }
  if (s.contains('profiles_username_lower_idx') || s.contains('username_format')) {
    return 'That username is taken or not allowed.';
  }
  if (s.contains('Invalid login credentials')) return 'Wrong email or password.';
  if (s.contains('Email not confirmed')) {
    return 'Check your email and tap the confirmation link first.';
  }
  if (s.contains('SocketException') || s.contains('Failed host lookup') || s.contains('ClientException')) {
    return 'Can\'t reach the server. Check your connection.';
  }
  final m = RegExp(r'message: ([^,]+)').firstMatch(s);
  return m != null ? m.group(1)! : 'Something went wrong. Please try again.';
}
