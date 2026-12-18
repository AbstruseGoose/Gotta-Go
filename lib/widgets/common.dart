import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../util/format.dart';

/// Colour for a 1–5 rating: green good, amber middling, red bad, grey unrated.
Color ratingColor(double? r) {
  if (r == null) return const Color(0xFF8A94A0);
  if (r >= 4) return const Color(0xFF1E9E5A);
  if (r >= 3) return const Color(0xFFE0A100);
  return const Color(0xFFD64545);
}

class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.value, this.size = 16});
  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.tertiary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            value >= i
                ? Icons.star_rounded
                : value >= i - 0.5
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded,
            size: size,
            color: color,
          ),
      ],
    );
  }
}

/// Tap-to-rate 1–5 stars. [value] 0 means unrated.
class StarInput extends StatelessWidget {
  const StarInput({super.key, required this.value, required this.onChanged, this.size = 34});
  final int value;
  final ValueChanged<int> onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.tertiary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(width: size + 6, height: size + 6),
            tooltip: '$i star${i == 1 ? '' : 's'}',
            onPressed: () => onChanged(value == i ? 0 : i),
            icon: Icon(
              value >= i ? Icons.star_rounded : Icons.star_outline_rounded,
              size: size,
              color: color,
            ),
          ),
      ],
    );
  }
}

/// Small rounded score badge, e.g. "4.3".
class ScoreBadge extends StatelessWidget {
  const ScoreBadge({super.key, required this.rating, this.large = false});
  final double? rating;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? 12 : 8, vertical: large ? 6 : 3),
      decoration: BoxDecoration(
        color: ratingColor(rating),
        borderRadius: BorderRadius.circular(large ? 12 : 8),
      ),
      child: Text(
        formatRating(rating),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: large ? 22 : 13,
        ),
      ),
    );
  }
}

class RatingBarRow extends StatelessWidget {
  const RatingBarRow({super.key, required this.label, required this.value});
  final String label;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(label, style: theme.textTheme.bodyMedium)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: value == null ? 0 : value! / 5,
                minHeight: 8,
                color: ratingColor(value),
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
          SizedBox(
            width: 36,
            child: Text(formatRating(value),
                textAlign: TextAlign.right, style: theme.textTheme.labelLarge),
          ),
        ],
      ),
    );
  }
}

/// Map marker: a teardrop pin coloured by rating.
class BathroomPin extends StatelessWidget {
  const BathroomPin({super.key, required this.bathroom, this.selected = false});
  final Bathroom bathroom;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = bathroom.status == BathroomStatus.closed
        ? const Color(0xFF5B6470)
        : ratingColor(bathroom.overall);
    final size = selected ? 46.0 : 36.0;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Icon(Icons.location_on, size: size, color: color, shadows: const [
          Shadow(blurRadius: 4, color: Color(0x55000000), offset: Offset(0, 1)),
        ]),
        Padding(
          padding: EdgeInsets.only(top: size * 0.16),
          child: Icon(
            bathroom.status == BathroomStatus.closed ? Icons.block : Icons.wc,
            size: size * 0.38,
            color: Colors.white,
          ),
        ),
      ],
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
        '${b.has(Amenity.wheelchair_accessible) ? ' · ♿' : ''}'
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
