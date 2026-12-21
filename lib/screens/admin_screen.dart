import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../data/repository.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import '../widgets/player.dart';

/// Moderator tools: the shared pool (new bathrooms + reports), and (admins) users.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (!app.role.isStaff) {
      return Scaffold(
        appBar: AppBar(title: const Text('Moderation')),
        body: const Center(child: Text('Moderators only.')),
      );
    }
    return DefaultTabController(
      length: app.role.isAdmin ? 2 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Moderation'),
          bottom: TabBar(tabs: [
            const Tab(text: 'Pool'),
            if (app.role.isAdmin) const Tab(text: 'Users'),
          ]),
        ),
        body: TabBarView(children: [
          const _ReportsTab(),
          if (app.role.isAdmin) const _UsersTab(),
        ]),
      ),
    );
  }
}

/// The shared pool: new bathrooms waiting for verification, and reports.
/// The first moderator to pick an item up claims it, and it disappears from
/// everyone else's list (live).
class _ReportsTab extends StatefulWidget {
  const _ReportsTab();

  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab> {
  List<QueueItem> _items = [];
  bool _loading = true;
  RealtimeChannel? _channel;
  Timer? _debounce;
  final _busy = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
    try {
      _channel = Repository.watchModQueue(() {
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 400), () => _load(quiet: true));
      });
    } catch (_) {
      // Live updates are a bonus; pull to refresh still works.
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final c = _channel;
    if (c != null) Repository.unwatch(c);
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) setState(() => _loading = true);
    try {
      final items = await Repository.modQueue();
      if (mounted) setState(() => _items = items);
    } catch (e) {
      if (mounted && !quiet) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(QueueItem item, Future<void> Function() action, {String? done}) async {
    setState(() => _busy.add(item.id));
    try {
      await action();
      if (mounted && done != null) showSnack(context, done);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy.remove(item.id));
      await _load(quiet: true);
    }
  }

  Future<void> _take(QueueItem item) async {
    await _run(item, () => Repository.claimQueueItem(item.id), done: "It's yours. It's gone from everyone else's list.");
  }

  Future<void> _finish(QueueItem item, String action, String done) async {
    if (action == 'hide') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Hide this bathroom?'),
          content: Text('${item.bathroomName ?? 'It'} disappears from the map and its adder loses the points for it.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hide')),
          ],
        ),
      );
      if (ok != true) return;
    }
    await _run(item, () => Repository.finishQueueItem(item.id, action), done: done);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _items.isEmpty) return const Center(child: CircularProgressIndicator());
    final me = AppScope.of(context).user?.id;
    final mine = _items.where((i) => i.claimedByMe(me)).toList();
    final pool = _items.where((i) => i.available).toList();
    final others = _items.where((i) => i.claimLive && !i.claimedByMe(me)).toList();
    final theme = Theme.of(context);

    Widget header(String text, {String? aside}) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
          child: Row(children: [
            Expanded(child: Text(text, style: theme.textTheme.titleSmall?.copyWith(color: Palette.gold))),
            if (aside != null) Text(aside, style: theme.textTheme.bodySmall),
          ]),
        );

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (mine.isNotEmpty) ...[
            header('YOURS', aside: 'Back to the pool after 30 min idle'),
            for (final i in mine) _card(i, mine: true),
          ],
          header('POOL', aside: '${pool.length} waiting'),
          if (pool.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: Text('Nothing waiting. Nice work.')),
            )
          else
            for (final i in pool) _card(i, mine: false),
          if (others.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text(
                'Being handled: ${others.map((i) => '${i.claimedByName ?? 'someone'} (${i.bathroomName ?? 'report'})').join(', ')}',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(QueueItem i, {required bool mine}) {
    final theme = Theme.of(context);
    final busy = _busy.contains(i.id);
    final r = i.report;
    final title = i.isReport ? 'Report · ${r?.reason.label ?? ''}' : 'New bathroom';
    final what = i.isReport
        ? (r?.stallNoteId != null
            ? 'Stall note: “${r?.stallNoteText ?? '(removed)'}”'
            : r?.photoId != null
            ? 'Photo at ${i.bathroomName ?? 'a bathroom'}'
            : r?.reviewId != null
                ? 'Review: “${r?.reviewText ?? '(no text)'}”'
                : i.bathroomName ?? 'A bathroom')
        : i.bathroomName ?? 'Unnamed';
    final details = <String>[
      if (!i.isReport && i.addedBy != null) 'Added by ${i.addedBy!.username}',
      if (!i.isReport) i.handPlaced ? 'hand-placed pin' : 'GPS pin',
      if (i.isReport && i.reporterName != null) 'Reported by ${i.reporterName}',
      timeAgo(i.createdAt),
    ];

    final actions = <Widget>[
      OutlinedButton(
        onPressed: i.bathroomId == null ? null : () => context.push('/b/${i.bathroomId}'),
        child: const Text('OPEN'),
      ),
      if (!mine)
        FilledButton(onPressed: busy ? null : () => _take(i), child: const Text('TAKE IT'))
      else ...[
        if (!i.isReport) ...[
          FilledButton(
            onPressed: busy ? null : () => _finish(i, 'verify', 'Verified. Thanks!'),
            child: const Text('VERIFY'),
          ),
          OutlinedButton(
            onPressed: busy ? null : () => _finish(i, 'hide', 'Hidden.'),
            child: const Text('HIDE'),
          ),
        ] else ...[
          FilledButton(
            onPressed: busy ? null : () => _finish(i, 'resolve', 'Resolved.'),
            child: const Text('RESOLVED'),
          ),
          OutlinedButton(
            onPressed: busy ? null : () => _finish(i, 'dismiss', 'Dismissed.'),
            child: const Text('DISMISS'),
          ),
          if (r?.stallNoteId != null)
            OutlinedButton(
              onPressed: busy ? null : () => _finish(i, 'hide_note', 'Note hidden, report resolved.'),
              child: const Text('HIDE NOTE'),
            )
          else if (i.bathroomId != null)
            OutlinedButton(
              onPressed: busy ? null : () => _finish(i, 'hide', 'Bathroom hidden, report resolved.'),
              child: const Text('HIDE BATHROOM'),
            ),
        ],
        TextButton(
          onPressed: busy ? null : () => _run(i, () => Repository.releaseQueueItem(i.id), done: 'Back in the pool.'),
          child: const Text('LET GO'),
        ),
      ],
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: PixelBox(
        shadow: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              PixelTag(i.isReport ? 'REPORT' : 'NEW', color: i.isReport ? Palette.lavender : Palette.mint),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
              if (i.addedBy != null && !i.isReport) AvatarView(avatar: i.addedBy!.avatar, size: 32),
            ]),
            const SizedBox(height: 8),
            Text(what, style: theme.textTheme.bodyLarge, maxLines: 3, overflow: TextOverflow.ellipsis),
            if (i.bathroomAddress != null && i.bathroomAddress!.isNotEmpty)
              Text(i.bathroomAddress!, style: theme.textTheme.bodySmall),
            if (i.isReport && (r?.details ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('“${r!.details}”', style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 4),
            Text(details.join(' · '), style: theme.textTheme.bodySmall),
            const SizedBox(height: 10),
            if (busy) const LinearProgressIndicator(),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ),
      ),
    );
  }
}

class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  final _search = TextEditingController();
  List<Profile> _users = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final u = await Repository.searchProfiles(_search.text);
      if (mounted) setState(() => _users = u);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setRole(Profile p, UserRole role) async {
    try {
      await Repository.setUserRole(p.id, role);
      if (!mounted) return;
      showSnack(context, '${p.username} is now ${role.label.toLowerCase()}.');
      _load();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  Future<void> _grant(Profile p) async {
    final amount = TextEditingController(text: '50');
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Give points to ${p.username}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Points (negative to take away)'),
            ),
            TextField(controller: note, decoration: const InputDecoration(labelText: 'Reason')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Give')),
        ],
      ),
    );
    final n = int.tryParse(amount.text.trim());
    final reason = note.text.trim();
    amount.dispose();
    note.dispose();
    if (ok != true || n == null || n == 0) return;
    try {
      await Repository.grantPoints(p.id, n, reason.isEmpty ? 'Bonus from GottaGo' : reason);
      if (!mounted) return;
      showSnack(context, '${n > 0 ? 'Gave' : 'Took'} ${n.abs()} points ${n > 0 ? 'to' : 'from'} ${p.username}.');
      _load();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final myId = AppScope.of(context).user?.id;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _search,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search by username',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => _load(),
          ),
        ),
        if (_loading) const LinearProgressIndicator(),
        Expanded(
          child: ListView.builder(
            itemCount: _users.length,
            itemBuilder: (context, i) {
              final p = _users[i];
              return ListTile(
                leading: AvatarView(avatar: p.avatar, size: 40),
                title: Row(children: [
                  Flexible(child: Text(p.username, overflow: TextOverflow.ellipsis)),
                  RoleBadge(role: p.role),
                ]),
                subtitle: Text('${p.role.label} · ${p.contributionCount} contributions · '
                    '${p.points} pts'),
                trailing: PopupMenuButton<Object>(
                  tooltip: 'Manage',
                  onSelected: (v) => v is UserRole ? _setRole(p, v) : _grant(p),
                  itemBuilder: (context) => [
                    if (p.id != myId)
                      for (final r in UserRole.values)
                        CheckedPopupMenuItem<Object>(value: r, checked: r == p.role, child: Text(r.label)),
                    const PopupMenuDivider(),
                    const PopupMenuItem<Object>(value: 'grant', child: Text('Give points…')),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
