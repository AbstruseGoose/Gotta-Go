import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../avatar/throne.dart';
import '../config.dart';
import '../data/repository.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../util/updates.dart';
import '../widgets/legal.dart';
import '../widgets/update_banner.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import '../widgets/player.dart';

final usernamePattern = RegExp(r'^[A-Za-z0-9_]{3,20}$');

String? validateUsername(String? v) {
  final s = (v ?? '').trim();
  if (s.length < 3 || s.length > 20) return '3–20 characters';
  if (!usernamePattern.hasMatch(s)) return 'Letters, numbers and _ only';
  return null;
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  List<Bathroom> _favorites = [];
  List<PointsEntry> _history = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = AppScope.read(context);
    try {
      await app.refreshUser();
      final results = await Future.wait([
        Repository.bathroomsByIds(app.favorites),
        Repository.pointsHistory(),
      ]);
      if (!mounted) return;
      setState(() {
        _favorites = results[0] as List<Bathroom>;
        _history = results[1] as List<PointsEntry>;
      });
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _rename(Profile p) async {
    final app = AppScope.read(context);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _UsernameDialog(current: p.username),
    );
    if (name == null || name == p.username) return;
    try {
      await Repository.updateUsername(name);
      await app.refreshUser();
    } catch (e) {
      if (!mounted) return;
      showSnack(context,
          e.toString().contains('profiles_username_lower_idx') ? 'That username is taken.' : friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final theme = Theme.of(context);
    final toTrusted = 10 - (p?.contributionCount ?? 0);
    final rank = rankFor(p?.points ?? 0);
    final next = nextRank(p?.points ?? 0);

    return Scaffold(
      appBar: AppBar(title: const Text('My account')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => context.push('/avatar'),
                    child: AvatarView(avatar: p?.avatar ?? ThroneConfig.basic, size: 120),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Flexible(
                            child: Text(p?.username ?? '…',
                                style: theme.textTheme.titleLarge, overflow: TextOverflow.ellipsis),
                          ),
                          if (p != null) RoleBadge(role: p.role, size: 20),
                          if (p != null)
                            IconButton(
                              tooltip: 'Change username',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () => _rename(p),
                            ),
                        ]),
                        Text(app.role.label, style: theme.textTheme.bodyMedium),
                        const SizedBox(height: 8),
                        Wrap(spacing: 8, runSpacing: 6, children: [
                          PointsPill(points: p?.balance ?? 0, onTap: () => context.push('/avatar')),
                          RankTag(points: p?.points ?? 0),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => context.push('/avatar'),
                      icon: const Icon(Icons.checkroom),
                      label: const Text('THRONE BUILDER'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/leaderboard'),
                      icon: const Icon(Icons.emoji_events_outlined),
                      label: const Text('LEADERBOARD'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: PixelBox(
                shadow: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rank.name, style: theme.textTheme.titleMedium?.copyWith(color: Palette.gold)),
                    const SizedBox(height: 4),
                    Text(rank.motto, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 6),
                    Text('Wallet: ${p?.balance ?? 0} points to spend',
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                    Text('${p?.points ?? 0} earned all-time · ${p?.contributionCount ?? 0} contributions',
                        style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text(
                      next == null
                          ? 'Top rank. Long may you reign.'
                          : 'Next rank: ${next.name} at ${next.points} earned',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (app.role == UserRole.user && toTrusted > 0) ...[
                      const SizedBox(height: 4),
                      Text('$toTrusted more contributions to become a Trusted contributor '
                          '(place and move pins by hand).', style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
            ),
            if (app.role.isStaff)
              ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: const Text('Moderation'),
                subtitle: app.poolWaiting > 0 ? Text('${app.poolWaiting} waiting in the pool') : null,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/admin'),
              ),
            const Divider(),
            _header('Flush Points'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Earn points, save them up, and spend them in the Throne Shop. What you buy is '
                  'yours for good. Your rank follows everything you\'ve earned, so spending never lowers it.',
                  style: theme.textTheme.bodySmall),
            ),
            for (final (what, pts) in const [
              ('Rate a bathroom (stars)', '+1'),
              ('Detailed rating: stars + 3 more ratings, or a written review', '+2'),
              ('Add a bathroom (GPS, on site)', '+1'),
              ('…with a photo', '+1'),
              ('…with details and a description', '+1'),
              ('Fresh Check — rate a spot nobody rated in 30+ days', '+1'),
              ('First Flush — first to rate someone\'s new add', '+1'),
              ('Status Report — a report a moderator confirms', '+1'),
              ('Helpful — 3 people mark your review helpful', '+1'),
              ('Weekly Streak — rated in 4 weeks running', '+3'),
            ])
              ListTile(
                dense: true,
                title: Text(what, style: theme.textTheme.bodyMedium),
                trailing: Text(pts,
                    style: const TextStyle(fontFamily: pixelDisplay, fontSize: 10, color: Palette.good)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                'Ratings count once per bathroom per 30 days, only within about 150 m. Hand-placed pins '
                'don\'t earn (moderators and admins are exempt from both). 15 points a day max. Points come back off if a moderator removes a post '
                'as fake.',
                style: theme.textTheme.bodySmall,
              ),
            ),
            const Divider(),
            _header('Points history'),
            if (_loading)
              const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator())
            else if (_history.isEmpty)
              const ListTile(title: Text('Nothing yet — go find a bathroom!'))
            else
              for (final h in _history.take(20))
                ListTile(
                  dense: true,
                  title: Text(h.note ?? h.kind,
                      style: h.revoked
                          ? theme.textTheme.bodyMedium?.copyWith(decoration: TextDecoration.lineThrough)
                          : theme.textTheme.bodyMedium),
                  subtitle: Text('${timeAgo(h.createdAt)}'
                      '${h.pending ? ' · pending' : h.revoked ? ' · removed' : h.spent ? ' · Throne Shop' : ''}'),
                  trailing: Text(
                    h.points > 0 ? '+${h.points}' : '${h.points}',
                    style: TextStyle(
                      fontFamily: pixelDisplay,
                      fontSize: 10,
                      color: h.revoked
                          ? theme.colorScheme.onSurfaceVariant
                          : h.pending
                              ? Palette.lavender
                              : h.points > 0
                                  ? Palette.good
                                  : theme.colorScheme.error,
                    ),
                  ),
                ),
            const Divider(),
            _header('Favorites'),
            if (!_loading && _favorites.isEmpty)
              const ListTile(title: Text('Tap ♡ on a bathroom to save it here.'))
            else
              for (final b in _favorites)
                BathroomTile(
                  bathroom: b,
                  distanceMeters: app.location == null ? null : metersBetween(app.location!, b.point),
                  favorite: true,
                  onTap: () => context.push('/b/${b.id}'),
                ),
            const Divider(),
            _header('Look'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: ValueListenableBuilder<ThemeMode>(
                valueListenable: themeController,
                builder: (context, mode, _) => SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: ThemeMode.light, label: Text('PORCELAIN')),
                    ButtonSegment(value: ThemeMode.dark, label: Text('ONYX')),
                    ButtonSegment(value: ThemeMode.system, label: Text('AUTO')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (m) => themeController.set(m.first),
                ),
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('About GottaGo'),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'GottaGo',
                applicationLegalese: 'Community-powered bathroom finder.\n'
                    '© Abstruse Networks LLC. Map data © OpenStreetMap contributors.\n'
                    'Fonts: Press Start 2P and Pixelify Sans (SIL Open Font License).',
              ),
            ),
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.system_update_outlined),
                title: const Text('Check for updates'),
                subtitle: Text(Updates.currentVersion == null ? 'GottaGo' : 'You have v${Updates.currentVersion}'),
                onTap: () async {
                  final info = await Updates.check(manual: true);
                  if (!context.mounted) return;
                  if (info == null) {
                    showSnack(context, "You're on the newest version.");
                  } else {
                    showUpdateDialog(context, info);
                  }
                },
              ),
            ListTile(
              leading: const Icon(Icons.block),
              title: const Text('Blocked players'),
              subtitle: Text(app.blocked.isEmpty ? 'None' : '${app.blocked.length} blocked'),
              onTap: () => showDialog<void>(context: context, builder: (_) => const _BlockedDialog()),
            ),
            ListTile(
              leading: const Icon(Icons.policy_outlined),
              title: const Text('Privacy Policy'),
              onTap: () => openLegal(AppConfig.privacyUrl),
            ),
            ListTile(
              leading: const Icon(Icons.gavel_outlined),
              title: const Text('Terms of Use'),
              onTap: () => openLegal(AppConfig.termsUrl),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: () async {
                await app.signOut();
                if (context.mounted) context.pop();
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
              title: Text('Delete account', style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => context.push('/delete-account'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _UsernameDialog extends StatefulWidget {
  const _UsernameDialog({required this.current});
  final String current;

  @override
  State<_UsernameDialog> createState() => _UsernameDialogState();
}

class _UsernameDialogState extends State<_UsernameDialog> {
  late final _ctrl = TextEditingController(text: widget.current);
  final _form = GlobalKey<FormState>();
  String? _taken;
  bool _checking = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final name = _ctrl.text.trim();
    if (name.toLowerCase() == widget.current.toLowerCase()) {
      Navigator.pop(context, name);
      return;
    }
    setState(() => _checking = true);
    bool ok;
    try {
      ok = await Repository.usernameAvailable(name);
    } catch (_) {
      ok = true; // let the save itself report a clash
    }
    if (!mounted) return;
    setState(() {
      _checking = false;
      _taken = ok ? null : 'That username is taken';
    });
    if (ok) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Username'),
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _ctrl,
          maxLength: 20,
          autofocus: true,
          decoration: InputDecoration(errorText: _taken, helperText: 'Shown on everything you post'),
          validator: validateUsername,
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _checking ? null : _submit, child: const Text('Save')),
      ],
    );
  }
}

class _BlockedDialog extends StatefulWidget {
  const _BlockedDialog();

  @override
  State<_BlockedDialog> createState() => _BlockedDialogState();
}

class _BlockedDialogState extends State<_BlockedDialog> {
  List<Player>? _players;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await Repository.blockedPlayers();
      if (mounted) setState(() => _players = p);
    } catch (e) {
      if (mounted) setState(() => _players = []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final players = _players;
    return AlertDialog(
      title: const Text('Blocked players'),
      content: SizedBox(
        width: 360,
        child: players == null
            ? const Center(child: CircularProgressIndicator())
            : players.isEmpty
                ? const Text("You haven't blocked anyone.")
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final p in players)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: AvatarView(avatar: p.avatar, size: 36),
                          title: Text(p.username),
                          trailing: TextButton(
                            onPressed: () async {
                              await AppScope.read(context).unblock(p.id);
                              _load();
                            },
                            child: const Text('Unblock'),
                          ),
                        ),
                    ],
                  ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))],
    );
  }
}
