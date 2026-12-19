import 'package:material_ui/material_ui.dart';

import '../avatar/throne.dart';
import '../avatar/throne_view.dart';
import '../models.dart';
import '../theme.dart';

/// A player's Throne Builder room as a square pixel avatar.
/// Small sizes show a close-up of the throne; large ones the whole room.
class AvatarView extends StatelessWidget {
  const AvatarView({super.key, required this.avatar, this.size = 40, this.ring});
  final ThroneConfig avatar;
  final double size;

  /// Optional frame colour (e.g. gold for the signed-in player).
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final border = size >= 72 ? 3.0 : 2.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: throneRoomBg,
        border: Border.all(color: ring ?? p.border, width: border),
      ),
      child: ThroneView(config: avatar, closeUp: size < 120),
    );
  }
}

/// Small icon after a username showing the player's role.
class RoleBadge extends StatelessWidget {
  const RoleBadge({super.key, required this.role, this.size = 15});
  final UserRole role;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (IconData? icon, Color color) = switch (role) {
      UserRole.trusted => (Icons.verified, Palette.water),
      UserRole.moderator => (Icons.shield, const Color(0xFF7E8BE0)),
      UserRole.admin => (Icons.workspace_premium, Palette.gold),
      UserRole.user => (null, Colors.transparent),
    };
    if (icon == null) return const SizedBox.shrink();
    return Tooltip(
      message: role.label,
      child: Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Icon(icon, size: size, color: color),
      ),
    );
  }
}

/// Avatar + username + role badge, as shown on posts.
class PlayerTag extends StatelessWidget {
  const PlayerTag({
    super.key,
    required this.player,
    this.avatarSize = 30,
    this.trailing,
    this.isMe = false,
    this.style,
    this.showRank = false,
  });

  final Player? player;
  final double avatarSize;
  final String? trailing;
  final bool isMe;
  final TextStyle? style;
  final bool showRank;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = player;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AvatarView(avatar: p?.avatar ?? ThroneConfig.basic, size: avatarSize),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            p == null ? 'someone' : (isMe ? '${p.username} (you)' : p.username),
            style: style ?? theme.textTheme.labelLarge,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (p != null) RoleBadge(role: p.role),
        if (p != null && showRank) ...[
          const SizedBox(width: 6),
          RankTag(points: p.points),
        ],
        if (trailing != null)
          Flexible(
            child: Text(' · $trailing', style: theme.textTheme.bodySmall, overflow: TextOverflow.ellipsis),
          ),
      ],
    );
  }
}

/// "INSPECTOR"-style rank chip.
class RankTag extends StatelessWidget {
  const RankTag({super.key, required this.points});
  final int points;

  @override
  Widget build(BuildContext context) =>
      PixelTag(rankFor(points).name.toUpperCase(), color: Palette.gold, fontSize: 7);
}

/// Flush Points pill for the app bar and profile.
class PointsPill extends StatelessWidget {
  const PointsPill({super.key, required this.points, this.onTap});
  final int points;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Material(
      color: Palette.gold,
      shape: RoundedRectangleBorder(side: BorderSide(color: p.border, width: 2)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Text(
            '$points PTS',
            style: TextStyle(fontFamily: pixelDisplay, fontSize: 9, color: p.ink, height: 1.2),
          ),
        ),
      ),
    );
  }
}
