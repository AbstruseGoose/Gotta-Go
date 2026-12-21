import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/legal.dart';

/// Delete my account. Reachable in the app (Account → Delete account) and on
/// the web (…/Gotta-Go/#/delete-account), as Google Play requires.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    try {
      await Repository.deleteMyAccount();
      final app = AppScope.read(context);
      await app.refreshUser();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Account deleted'),
          content: const Text('Your account and everything tied to it are gone. Thanks for using GottaGo.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
        ),
      );
      if (mounted) context.go('/');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final theme = Theme.of(context);
    final name = app.profile?.username;
    final matches = name != null && _confirm.text.trim().toLowerCase() == name.toLowerCase();

    return Scaffold(
      appBar: AppBar(title: const Text('Delete account')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              PixelBox(
                shadow: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('What gets deleted', style: theme.textTheme.titleMedium?.copyWith(color: Palette.gold)),
                    const SizedBox(height: 8),
                    for (final line in const [
                      'Your account: email, username, password and avatar',
                      'Your reviews, photos, stall notes and check-ins',
                      'Your Flush Points, rank, shop items and favourites',
                      'Your reports and blocks',
                    ])
                      Text('▸ $line', style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 12),
                    Text('What stays', style: theme.textTheme.titleMedium?.copyWith(color: Palette.gold)),
                    const SizedBox(height: 8),
                    Text(
                      'Bathrooms you added stay on the map for everyone, no longer linked to you. '
                      'Deleting is permanent and can\'t be undone. Backups clear within 30 days.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (!app.signedIn) ...[
                Text('Sign in to the account you want to delete.', style: theme.textTheme.bodyLarge),
                const SizedBox(height: 12),
                FilledButton(onPressed: () => context.push('/signin'), child: const Text('SIGN IN')),
                const SizedBox(height: 12),
                Text(
                  "Can't sign in? Email ${AppConfig.supportEmail} from the address on your account and "
                  "we'll delete it for you.",
                  style: theme.textTheme.bodySmall,
                ),
              ] else ...[
                Text('Type your username ($name) to confirm.', style: theme.textTheme.bodyLarge),
                const SizedBox(height: 8),
                TextField(
                  controller: _confirm,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: 'Username', border: OutlineInputBorder()),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: matches && !_busy ? _delete : null,
                  child: Text(_busy ? 'DELETING…' : 'DELETE MY ACCOUNT FOREVER'),
                ),
              ],
              const SizedBox(height: 20),
              TextButton(onPressed: () => openLegal(AppConfig.privacyUrl), child: const Text('Privacy Policy')),
            ],
          ),
        ),
      ),
    );
  }
}
