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

/// Figma 00f — Log In, with the 00f1 error state.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _emailError;
  String? _passwordError;
  ({String title, String message})? _banner;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (ref.read(authProvider).expired) {
      _banner = (title: 'Session ended', message: 'For your security, please log in again.');
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _emailError = Validators.email(_email.text);
      _passwordError = _password.text.isEmpty ? 'Enter your password' : null;
    });
    if (_emailError != null || _passwordError != null) return;

    setState(() {
      _loading = true;
      _banner = null;
    });
    try {
      await ref.read(authProvider.notifier).login(_email.text.trim(), _password.text);
    } on ApiException catch (e) {
      setState(() => _banner = switch (e.code) {
            'ACCOUNT_SUSPENDED' => (title: 'Account suspended', message: 'Your account is suspended. Contact VALOR support if you think this is a mistake.'),
            'ACCOUNT_BANNED' => (title: 'Account banned', message: 'This account was banned for breaking the VALOR rules.'),
            'ACCOUNT_DELETED' => (title: 'Account deleted', message: 'This account was deleted. Create a new account to play again.'),
            'TOO_MANY_REQUESTS' => (title: 'Too many attempts', message: 'Wait a few minutes, then try again.'),
            _ => (title: 'Couldn’t log you in', message: 'Check your email and password and your connection, then try again.'),
          });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Welcome back',
      subtitle: 'Log in to keep sharing and battling.',
      onBack: () => context.go('/welcome'),
      action: ValorButton(label: _banner != null ? 'Try again' : 'Log In', loading: _loading, onPressed: _submit),
      children: [
        if (_banner != null) ...[
          ValorBanner(title: _banner!.title, message: _banner!.message),
          const SizedBox(height: 16),
        ],
        const SizedBox(height: 4),
        ValorTextField(
          label: 'Email',
          hint: 'you@example.com',
          helper: 'The email on your account',
          controller: _email,
          error: _emailError,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          onChanged: (_) => _emailError == null ? null : setState(() => _emailError = null),
        ),
        const SizedBox(height: 12),
        ValorTextField(
          label: 'Password',
          helper: 'Keep it private',
          controller: _password,
          error: _passwordError,
          password: true,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.password],
          onSubmitted: (_) => _submit(),
          onChanged: (_) => _passwordError == null ? null : setState(() => _passwordError = null),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextLink(padding: const EdgeInsets.only(left: 12), label: 'Forgot password?', onTap: () => context.push('/forgot-password', extra: _email.text.trim())),
        ),
        const SizedBox(height: 4),
        SwitchRow(text: 'New to VALOR?', link: 'Create Account', onTap: () => context.go('/sign-up')),
      ],
    );
  }
}
