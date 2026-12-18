import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import '../widgets/player.dart';

/// Moderator tools: the report queue, and (admins) user roles.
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
            const Tab(text: 'Reports'),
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

class _ReportsTab extends StatefulWidget {
  const _ReportsTab();

  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab> {
  List<Report> _reports = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await Repository.openReports();
      if (mounted) setState(() => _reports = r);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _close(Report r, bool resolved) async {
    try {
      await Repository.closeReport(r.id, resolved: resolved);
      if (mounted) setState(() => _reports.remove(r));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: _reports.isEmpty
          ? ListView(children: const [
              SizedBox(height: 120),
              Center(child: Text('No open reports. 🎉')),
            ])
          : ListView.separated(
              itemCount: _reports.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final r = _reports[i];
                final target = r.photoId != null
                    ? 'Photo'
                    : r.reviewId != null
                        ? 'Review: “${r.reviewText ?? '(no text)'}”'
                        : 'Bathroom: ${r.bathroomName ?? r.bathroomId}';
                return ListTile(
                  isThreeLine: true,
                  title: Text(r.reason.label),
                  subtitle: Text(
                    '$target\n${r.details ?? ''}${(r.details ?? '').isEmpty ? '' : ' · '}${timeAgo(r.createdAt)}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: r.bathroomId == null ? null : () => context.push('/b/${r.bathroomId}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Dismiss',
                        icon: const Icon(Icons.close),
                        onPressed: () => _close(r, false),
                      ),
                      IconButton(
                        tooltip: 'Resolved',
                        icon: const Icon(Icons.check),
                        onPressed: () => _close(r, true),
                      ),
                    ],
                  ),
                );
              },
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
