import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../data/repository.dart';
import '../widgets/legal.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/pixel.dart';
import 'profile_screen.dart' show validateUsername;

/// Email + password sign in / sign up. Pops `true` once signed in.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _signUp = false;
  bool _agree = false;
  bool _busy = false;
  bool _obscure = true;
  String? _notice;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    final app = AppScope.read(context);
    try {
      if (_signUp) {
        if (!_agree) {
          showSnack(context, 'Please agree to the Terms of Use to create an account.');
          return;
        }
        if (!await Repository.usernameAvailable(_name.text.trim())) {
          if (mounted) showSnack(context, 'That username is taken — try another.');
          return;
        }
        final res = await db.auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
          emailRedirectTo: AppConfig.confirmUrl,
          data: {'username': _name.text.trim(), 'terms_version': AppConfig.termsVersion},
        );
        if (res.session == null) {
          if (!mounted) return;
          setState(() {
            _signUp = false;
            _notice = 'Almost there! Check ${_email.text.trim()} for an email from GottaGo, tap '
                '"Confirm", then come back here and sign in.';
          });
          return;
        }
      } else {
        await db.auth.signInWithPassword(email: _email.text.trim(), password: _password.text);
      }
      await app.refreshUser();
      if (mounted) context.pop(true);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      showSnack(context, 'Type your email above first.');
      return;
    }
    try {
      await db.auth.resetPasswordForEmail(email, redirectTo: AppConfig.resetUrl);
      if (mounted) {
        setState(() => _notice = 'Reset link sent to $email. Open it on this phone or a computer '
            'to choose a new password.');
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(_signUp ? 'Create account' : 'Sign in')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(24),
              shrinkWrap: true,
              children: [
                const Center(child: PixelToilet(size: 64)),
                const SizedBox(height: 8),
                Text(
                  'Browsing is open to everyone. Sign in to add bathrooms and rate them — earn points and spend them on your Throne.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                if (_notice != null)
                  Card(
                    color: theme.colorScheme.secondaryContainer,
                    child: Padding(padding: const EdgeInsets.all(12), child: Text(_notice!)),
                  ),
                if (_signUp) ...[
                  TextFormField(
                    controller: _name,
                    maxLength: 20,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      helperText: 'Shown with your toilet avatar on everything you post',
                      border: OutlineInputBorder(),
                    ),
                    validator: validateUsername,
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
                  validator: (v) =>
                      (v == null || !v.contains('@') || !v.contains('.')) ? 'Enter a valid email' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'Password',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) => (v == null || v.length < 8) ? 'At least 8 characters' : null,
                  onFieldSubmitted: (_) => _submit(),
                ),
                if (_signUp) ...[
                  const SizedBox(height: 8),
                  TermsCheckbox(value: _agree, onChanged: (v) => setState(() => _agree = v)),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _busy || (_signUp && !_agree) ? null : _submit,
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  child: _busy
                      ? const SizedBox(
                          width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_signUp ? 'Create account' : 'Sign in'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() {
                    _signUp = !_signUp;
                    _notice = null;
                  }),
                  child: Text(_signUp ? 'Have an account? Sign in' : 'New here? Create an account'),
                ),
                if (!_signUp)
                  TextButton(onPressed: _forgot, child: const Text('Forgot password?')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
