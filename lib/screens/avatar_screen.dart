import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/player.dart';

/// "Your Throne": pick a toilet, colour, add-on and backdrop; unlock more with points.
class AvatarScreen extends StatefulWidget {
  const AvatarScreen({super.key});

  @override
  State<AvatarScreen> createState() => _AvatarScreenState();
}

class _AvatarScreenState extends State<AvatarScreen> {
  PlayerAvatar? _draft;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = AppScope.read(context);
    try {
      await app.loadCatalog();
      await app.refreshUser();
      if (!mounted) return;
      setState(() => _draft ??= app.profile?.avatar ?? const PlayerAvatar());
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final app = AppScope.read(context);
    setState(() => _saving = true);
    try {
      await Repository.saveAvatar(_draft!);
      await app.refreshUser();
      if (!mounted) return;
      showSnack(context, 'Looking good. Your new throne shows on all your posts.');
      context.pop();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _tap(AvatarItem item) async {
    final app = AppScope.read(context);
    if (item.usableBy(app.role, app.unlocks)) {
      setState(() => _draft = _draft!.withSlot(item.slot, item.id));
      return;
    }
    final preview = _draft!.withSlot(item.slot, item.id);
    final balance = app.profile?.points ?? 0;
    final canAfford = balance >= item.costPoints;
    final isRole = item.unlock == UnlockMethod.role;

    final buy = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: AvatarView(avatar: preview, size: 120),
        title: Text(item.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (item.era != null) Text(item.era!, style: Theme.of(context).textTheme.labelLarge),
            if (item.description != null) ...[
              const SizedBox(height: 6),
              Text(item.description!, textAlign: TextAlign.center),
            ],
            const SizedBox(height: 12),
            Text(
              isRole
                  ? _roleHowTo(item.requiredRole!)
                  : canAfford
                      ? 'Unlock for ${item.costPoints} points? You have $balance.'
                      : 'Costs ${item.costPoints} points. You have $balance — '
                          'earn more by adding bathrooms (+10), reviews (+5) and photos (+5).',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Close')),
          if (!isRole && canAfford)
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.lock_open),
              label: Text('Unlock · ${item.costPoints} pts'),
            ),
        ],
      ),
    );
    if (buy != true || !mounted) return;
    try {
      await Repository.unlockAvatarItem(item.id);
      await app.refreshUser();
      if (!mounted) return;
      setState(() => _draft = preview);
      showSnack(context, '${item.name} unlocked! Tap Save to wear it.');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  String _roleHowTo(UserRole role) => switch (role) {
        UserRole.trusted =>
          'Reserved for Trusted contributors. You become one automatically at 10 contributions.',
        UserRole.moderator => 'Reserved for GottaGo moderators.',
        UserRole.admin => 'Reserved for GottaGo admins.',
        UserRole.user => '',
      };

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final draft = _draft;
    final dirty = draft != null && draft != app.profile?.avatar;

    if (draft == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Your throne')),
        body: Center(
          child: _loading ? const CircularProgressIndicator() : Text(_error ?? 'Sign in first.'),
        ),
      );
    }

    final theme = Theme.of(context);
    return DefaultTabController(
      length: AvatarSlot.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Your throne'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                onPressed: dirty && !_saving ? _save : null,
                child: const Text('Save'),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  AvatarView(avatar: draft, size: 112),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Flexible(
                            child: Text(app.profile?.username ?? '',
                                style: theme.textTheme.titleLarge, overflow: TextOverflow.ellipsis),
                          ),
                          RoleBadge(role: app.role, size: 20),
                        ]),
                        const SizedBox(height: 6),
                        PointsPill(points: app.profile?.points ?? 0),
                        const SizedBox(height: 6),
                        Text('Shows next to your name on every review, photo and bathroom you add.',
                            style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [for (final s in AvatarSlot.values) Tab(text: s.label)],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  for (final slot in AvatarSlot.values) _grid(slot, draft, app),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grid(AvatarSlot slot, PlayerAvatar draft, AppState app) {
    final items = app.catalog.where((i) => i.slot == slot).toList();
    final theme = Theme.of(context);
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 130,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.72,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        final selected = draft.slotValue(slot) == item.id;
        final usable = item.usableBy(app.role, app.unlocks);
        final lockLabel = switch (item.unlock) {
          UnlockMethod.free => null,
          UnlockMethod.points => usable ? 'Owned' : '${item.costPoints} pts',
          UnlockMethod.role => usable ? item.requiredRole!.label : '${item.requiredRole!.label} only',
        };
        return Material(
          color: selected ? theme.colorScheme.primaryContainer : theme.colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: selected ? theme.colorScheme.primary : Colors.transparent,
              width: 2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _tap(item),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  Stack(
                    children: [
                      Opacity(
                        opacity: usable ? 1 : 0.55,
                        child: AvatarView(avatar: draft.withSlot(slot, item.id), size: 84),
                      ),
                      if (!usable)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            radius: 13,
                            backgroundColor: theme.colorScheme.surface,
                            child: Icon(
                              item.unlock == UnlockMethod.role ? Icons.workspace_premium : Icons.lock,
                              size: 16,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(item.name,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium),
                  if (item.era != null)
                    Text(item.era!, style: theme.textTheme.bodySmall),
                  if (lockLabel != null)
                    Text(lockLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: usable ? theme.colorScheme.primary : theme.colorScheme.tertiary,
                          fontWeight: FontWeight.w700,
                        )),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
