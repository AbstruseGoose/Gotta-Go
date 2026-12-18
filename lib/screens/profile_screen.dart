import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../util/format.dart';
import '../widgets/common.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  List<Bathroom> _favorites = [];
  bool _loadingFavs = true;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final app = AppScope.read(context);
    try {
      final list = await Repository.bathroomsByIds(app.favorites);
      if (mounted) setState(() => _favorites = list);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _loadingFavs = false);
    }
  }

  Future<void> _rename(Profile p) async {
    final ctrl = TextEditingController(text: p.displayName ?? '');
    final app = AppScope.read(context);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Display name'),
        content: TextField(controller: ctrl, maxLength: 40, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, ctrl.text), child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.trim().isEmpty) return;
    try {
      await Repository.updateDisplayName(name);
      await app.refreshUser();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final theme = Theme.of(context);
    final toTrusted = 10 - (p?.contributionCount ?? 0);
    final initial = (p?.displayName ?? '').trim();

    return Scaffold(
      appBar: AppBar(title: const Text('My account')),
      body: ListView(
        children: [
          ListTile(
            leading: CircleAvatar(
              child: Text(initial.isEmpty ? '?' : initial[0].toUpperCase()),
            ),
            title: Text(p?.displayName ?? 'Anonymous', style: theme.textTheme.titleMedium),
            subtitle: Text(app.user?.email ?? ''),
            trailing: p == null
                ? null
                : IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _rename(p)),
          ),
          ListTile(
            leading: const Icon(Icons.verified_outlined),
            title: Text(app.role.label),
            subtitle: Text(
              '${p?.contributionCount ?? 0} contributions'
              '${app.role == UserRole.user && toTrusted > 0 ? ' · $toTrusted more to become a trusted contributor (place pins by hand, fix locations)' : ''}',
            ),
          ),
          if (app.role.isStaff)
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: const Text('Moderation'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/admin'),
            ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text('Favorites', style: theme.textTheme.titleMedium),
          ),
          if (_loadingFavs)
            const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator())
          else if (_favorites.isEmpty)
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
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About GottaGo'),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'GottaGo',
              applicationLegalese: 'Community-powered bathroom finder.\n'
                  '© Abstruse Networks LLC. Map data © OpenStreetMap contributors.',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            onTap: () async {
              await app.signOut();
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
    );
  }
}
