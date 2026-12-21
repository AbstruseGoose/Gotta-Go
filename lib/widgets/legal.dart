import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'common.dart';
import 'pixel.dart';

Future<void> openLegal(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// "I agree to the Terms of Use and Privacy Policy" with tappable links.
class TermsCheckbox extends StatelessWidget {
  const TermsCheckbox({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final link = TextStyle(color: theme.colorScheme.primary, decoration: TextDecoration.underline);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text.rich(
              TextSpan(
                style: theme.textTheme.bodyMedium,
                children: [
                  const TextSpan(text: 'I agree to the '),
                  TextSpan(
                    text: 'Terms of Use',
                    style: link,
                    recognizer: TapGestureRecognizer()..onTap = () => openLegal(AppConfig.termsUrl),
                  ),
                  const TextSpan(text: ' and '),
                  TextSpan(
                    text: 'Privacy Policy',
                    style: link,
                    recognizer: TapGestureRecognizer()..onTap = () => openLegal(AppConfig.privacyUrl),
                  ),
                  const TextSpan(text: '. No harassment, nothing sexual or hateful, no fake listings.'),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Signed-in players who haven't accepted the current Terms see this
/// instead of the app until they accept (or sign out).
class TermsGate extends StatefulWidget {
  const TermsGate({super.key, required this.child});
  final Widget child;

  @override
  State<TermsGate> createState() => _TermsGateState();
}

class _TermsGateState extends State<TermsGate> {
  bool _agree = false;
  bool _busy = false;
  bool _autoTried = false;
  bool _deleteMode = false;
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _deleteAccount() async {
    setState(() => _busy = true);
    try {
      await Repository.deleteMyAccount();
      if (mounted) await AppScope.read(context).refreshUser();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _accept() async {
    setState(() => _busy = true);
    try {
      await AppScope.read(context).acceptTerms();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (!app.needsTerms) return widget.child;

    // Ticked the box when signing up: record it without asking again.
    final meta = app.user?.userMetadata?['terms_version'];
    if (!_autoTried && meta is num && meta >= AppConfig.termsVersion) {
      _autoTried = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _accept());
    }

    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                const Center(child: PixelToilet(size: 56)),
                const SizedBox(height: 16),
                const Text('HOUSE RULES',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: pixelDisplay, fontSize: 15, color: Palette.gold)),
                const SizedBox(height: 16),
                Text(
                  'GottaGo is built by the people who use it. Before you post, please agree to keep it useful and kind:',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 10),
                for (final rule in const [
                  'Real bathrooms and honest reviews. No fake listings or spam.',
                  'No harassment, hate, threats, or sharing other people\'s private info.',
                  'Nothing sexual, and zero tolerance for anything that exploits children.',
                  'Photos of the facilities only. No people in stalls, ever.',
                  'Moderators can remove posts and accounts that break the rules.',
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('▸ ', style: TextStyle(color: Palette.gold)),
                      Expanded(child: Text(rule, style: theme.textTheme.bodyMedium)),
                    ]),
                  ),
                const SizedBox(height: 12),
                TermsCheckbox(value: _agree, onChanged: (v) => setState(() => _agree = v)),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _agree && !_busy ? _accept : null,
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  child: Text(_busy ? '…' : 'I AGREE'),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: () => app.signOut(), child: const Text('Sign out instead')),
                TextButton(
                  onPressed: () => setState(() => _deleteMode = !_deleteMode),
                  child: const Text('Delete my account'),
                ),
                if (_deleteMode) ...[
                  Text(
                    'This deletes your account, reviews, photos, notes, check-ins and points for good. '
                    'Bathrooms you added stay on the map. Type your username (${app.profile?.username}) to confirm.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _confirm,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Username', border: OutlineInputBorder()),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.error,
                      foregroundColor: theme.colorScheme.onError,
                    ),
                    onPressed: !_busy &&
                            _confirm.text.trim().toLowerCase() == (app.profile?.username ?? '').toLowerCase()
                        ? _deleteAccount
                        : null,
                    child: const Text('DELETE FOREVER'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
