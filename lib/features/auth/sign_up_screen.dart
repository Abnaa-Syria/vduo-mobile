import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_chrome.dart';
import '../../ui/valor_text_field.dart';
import 'auth_controller.dart';
import 'auth_scaffold.dart';
import 'validators.dart';

/// Figma 00e — Sign Up.
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key, this.referralCode});

  /// From an invite link (handled with the invite screens later).
  final String? referralCode;

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final Map<String, String?> _errors = {};
  String? _banner;
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_username, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _clear(String field) {
    if (_errors[field] != null) setState(() => _errors[field] = null);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _errors
        ..['username'] = Validators.username(_username.text)
        ..['email'] = Validators.email(_email.text)
        ..['password'] = Validators.newPassword(_password.text)
        ..['confirm'] = _confirm.text.isEmpty
            ? 'Re-enter your password'
            : _confirm.text != _password.text
                ? 'Passwords don’t match'
                : null;
    });
    if (_errors.values.any((e) => e != null)) return;

    setState(() {
      _loading = true;
      _banner = null;
    });
    try {
      final referral = await ref.read(authProvider.notifier).register(
            username: _username.text.trim(),
            email: _email.text.trim(),
            password: _password.text,
            referralCode: widget.referralCode,
          );
      if (mounted && referral == 'APPLIED') {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invite applied — your friend gets popularity points.')));
      }
    } on ApiException catch (e) {
      setState(() {
        if (e.code == 'CONFLICT') {
          if (e.fields.contains('username')) _errors['username'] = 'This username is taken';
          if (e.fields.contains('email')) _errors['email'] = 'An account with this email already exists';
        } else if (e.code == 'VALIDATION_ERROR' && e.fields.isNotEmpty) {
          for (final f in e.fields) {
            _errors[f] = e.message;
          }
        } else {
          _banner = e.isNetwork ? 'No connection. Check your internet and try again.' : e.message;
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Create your account',
      subtitle: 'Join VALOR to share clips and enter battles.',
      onBack: () => context.go('/welcome'),
      action: ValorButton(label: 'Create Account', loading: _loading, onPressed: _submit),
      children: [
        if (_banner != null) ...[
          ValorBanner(title: 'Couldn’t create your account', message: _banner),
          const SizedBox(height: 16),
        ],
        const SizedBox(height: 4),
        ValorTextField(
          label: 'Username',
          hint: 'Choose a username',
          helper: 'Shown on your profile',
          controller: _username,
          error: _errors['username'],
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newUsername],
          onChanged: (_) => _clear('username'),
        ),
        const SizedBox(height: 12),
        ValorTextField(
          label: 'Email',
          hint: 'you@example.com',
          helper: 'Used to log in',
          controller: _email,
          error: _errors['email'],
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          onChanged: (_) => _clear('email'),
        ),
        const SizedBox(height: 12),
        ValorTextField(
          label: 'Password',
          helper: 'Keep it private',
          controller: _password,
          error: _errors['password'],
          password: true,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: (_) => _clear('password'),
        ),
        const SizedBox(height: 12),
        ValorTextField(
          label: 'Confirm password',
          helper: 'Re-enter your password',
          controller: _confirm,
          error: _errors['confirm'],
          password: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          onChanged: (_) => _clear('confirm'),
        ),
        const SizedBox(height: 16),
        SwitchRow(text: 'Already have an account?', link: 'Log In', onTap: () => context.go('/login')),
      ],
    );
  }
}
