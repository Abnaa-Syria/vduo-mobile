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

/// Figma 00g — Forgot Password.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.initialEmail);
  String? _error;
  String? _failure;
  bool _sent = false;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = Validators.email(_email.text));
    if (_error != null) return;
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      await ref.read(authProvider.notifier).forgotPassword(_email.text.trim());
      setState(() => _sent = true);
    } on ApiException catch (e) {
      setState(() => _failure = e.code == 'TOO_MANY_REQUESTS' ? 'Too many attempts. Wait a few minutes, then try again.' : e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _backToLogin() => context.canPop() ? context.pop() : context.go('/login');

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Reset your password',
      subtitle: 'Enter the email for your VALOR account.',
      onBack: _backToLogin,
      action: _sent
          ? ValorButton(label: 'Back to Log In', onPressed: _backToLogin)
          : ValorButton(label: 'Reset Password', loading: _loading, onPressed: _submit),
      children: [
        if (_sent) ...[
          const ValorBanner(
            tone: BannerTone.success,
            title: 'Check your email',
            message: 'If an account uses this email, a reset link is on its way. The link works for 60 minutes.',
          ),
          const SizedBox(height: 16),
        ] else if (_failure != null) ...[
          ValorBanner(title: 'Couldn’t send the link', message: _failure),
          const SizedBox(height: 16),
        ],
        const SizedBox(height: 4),
        ValorTextField(
          label: 'Email',
          hint: 'you@example.com',
          helper: 'The email on your account',
          controller: _email,
          error: _error,
          enabled: !_sent,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          onSubmitted: (_) => _submit(),
          onChanged: (_) => _error == null ? null : setState(() => _error = null),
        ),
        const SizedBox(height: 16),
        SwitchRow(text: 'Remembered it?', link: 'Back to Log In', onTap: _backToLogin),
      ],
    );
  }
}
