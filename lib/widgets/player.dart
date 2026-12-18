import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../avatar/avatar_art.dart';
import '../models.dart';

final _svgCache = <PlayerAvatar, String>{};

String _svgFor(PlayerAvatar a) => _svgCache.putIfAbsent(
      a,
      () => composeAvatarSvg(model: a.model, color: a.color, addon: a.addon, backdrop: a.backdrop),
    );

/// A player's toilet, in a circle.
class AvatarView extends StatelessWidget {
  const AvatarView({super.key, required this.avatar, this.size = 40, this.ring});
  final PlayerAvatar avatar;
  final double size;

  /// Optional ring colour (e.g. to mark the signed-in player on a leaderboard).
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final pic = ClipOval(
      child: SvgPicture.string(
        _svgFor(avatar),
        width: size,
        height: size,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      ),
    );
    return SizedBox(
      width: size,
      height: size,
      child: ring == null
          ? pic
          : DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: ring!, width: size > 60 ? 4 : 2),
              ),
              child: Padding(padding: EdgeInsets.all(size > 60 ? 3 : 1.5), child: pic),
            ),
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
      UserRole.trusted => (Icons.verified, const Color(0xFF0E7C86)),
      UserRole.moderator => (Icons.shield, const Color(0xFF3E6FB5)),
      UserRole.admin => (Icons.workspace_premium, const Color(0xFFD4A017)),
      UserRole.user => (null, Colors.transparent),
    };
    if (icon == null) return const SizedBox.shrink();
    return Tooltip(
      message: role.label,
      child: Padding(
        padding: const EdgeInsets.only(left: 3),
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
    this.avatarSize = 28,
    this.trailing,
    this.isMe = false,
    this.style,
  });

  final Player? player;
  final double avatarSize;
  final String? trailing;
  final bool isMe;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = player;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AvatarView(avatar: p?.avatar ?? const PlayerAvatar(), size: avatarSize),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            p == null ? 'someone' : (isMe ? '${p.username} (you)' : p.username),
            style: style ?? theme.textTheme.labelLarge,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (p != null) RoleBadge(role: p.role),
        if (trailing != null)
          Flexible(
            child: Text(
              ' · $trailing',
              style: theme.textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }
}

/// Points pill, GasBuddy-style.
class PointsPill extends StatelessWidget {
  const PointsPill({super.key, required this.points, this.onTap});
  final int points;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.tertiaryContainer,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.stars_rounded, size: 18, color: scheme.onTertiaryContainer),
              const SizedBox(width: 4),
              Text('$points pts',
                  style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onTertiaryContainer)),
            ],
          ),
        ),
      ),
    );
  }
}
