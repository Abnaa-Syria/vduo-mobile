import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/legal.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/vduo_tokens.dart';
import '../../ui/vduo_button.dart';
import '../../ui/vduo_chrome.dart';
import '../../ui/vduo_text_field.dart';
import '../../ui/vduo_widgets.dart';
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

  /// Terms of Use + Privacy Policy accepted (required to create an account).
  bool _agreed = false;
  bool _agreeError = false;

  /// Inviter from the referral code (null until looked up); [_inviteInvalid] when the code is unknown.
  String? _inviter;
  bool _inviteInvalid = false;

  @override
  void initState() {
    super.initState();
    final code = widget.referralCode?.trim();
    if (code != null && code.isNotEmpty) _lookup(code);
  }

  Future<void> _lookup(String code) async {
    try {
      final data = await ref.read(apiClientProvider).get<Map<String, dynamic>>('/v1/auth/referral/${Uri.encodeComponent(code)}');
      if (mounted) setState(() => _inviter = data['username'] as String?);
    } on ApiException catch (e) {
      if (mounted && e.code == 'NOT_FOUND') setState(() => _inviteInvalid = true);
    }
  }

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
      _agreeError = !_agreed;
    });
    if (_errors.values.any((e) => e != null) || !_agreed) return;

    setState(() {
      _loading = true;
      _banner = null;
    });
    try {
      // The account-created screen (router) shows the referral result.
      await ref.read(authProvider.notifier).register(
            username: _username.text.trim(),
            email: _email.text.trim(),
            password: _password.text,
            referralCode: widget.referralCode,
          );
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
      subtitle: _inviter != null ? '$_inviter invited you. Create your account to join Vduo.' : 'Join Vduo to share clips and enter battles.',
      header: _inviter == null ? null : _InvitedPill(name: _inviter!),
      onBack: () => context.go('/welcome'),
      action: VduoButton(label: 'Create Account', loading: _loading, onPressed: _submit),
      children: [
        if (_banner != null) ...[
          VduoBanner(title: 'Couldn’t create your account', message: _banner),
          const SizedBox(height: 16),
        ],
        if (_inviteInvalid && _banner == null) ...[
          const VduoBanner(tone: BannerTone.info, title: 'This invite link isn’t valid', message: 'You can still create your account. No referral will be applied.'),
          const SizedBox(height: 16),
        ],
        const SizedBox(height: 4),
        VduoTextField(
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
        VduoTextField(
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
        VduoTextField(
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
        VduoTextField(
          label: 'Confirm password',
          helper: 'Re-enter your password',
          controller: _confirm,
          error: _errors['confirm'],
          password: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          onChanged: (_) => _clear('confirm'),
        ),
        const SizedBox(height: 12),
        _TermsAgreement(
          value: _agreed,
          error: _agreeError,
          onChanged: (v) => setState(() {
            _agreed = v;
            if (v) _agreeError = false;
          }),
        ),
        const SizedBox(height: 4),
        SwitchRow(text: 'Already have an account?', link: 'Log In', onTap: () => context.go('/login')),
      ],
    );
  }
}

/// Required agreement to the Terms of Use (which ban objectionable content) and the Privacy Policy.
class _TermsAgreement extends StatefulWidget {
  const _TermsAgreement({required this.value, required this.error, required this.onChanged});
  final bool value;
  final bool error;
  final ValueChanged<bool> onChanged;

  @override
  State<_TermsAgreement> createState() => _TermsAgreementState();
}

class _TermsAgreementState extends State<_TermsAgreement> {
  late final _terms = TapGestureRecognizer()..onTap = () => openLegal(context, LegalLinks.terms);
  late final _privacy = TapGestureRecognizer()..onTap = () => openLegal(context, LegalLinks.privacy);

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final link = VduoText.secondary.copyWith(color: t.accentText, fontWeight: FontWeight.w600);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 28,
          height: 28,
          child: Checkbox(
            value: widget.value,
            onChanged: (v) => widget.onChanged(v ?? false),
            activeColor: t.accent,
            checkColor: t.onAccent,
            side: BorderSide(color: widget.error ? VduoTokens.error : t.borderControl, width: 1.5),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            semanticLabel: 'I agree to the Terms of Use and Privacy Policy',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text.rich(
              TextSpan(style: VduoText.secondary.copyWith(color: t.textSecondary), children: [
                const TextSpan(text: 'I agree to the '),
                TextSpan(text: 'Terms of Use', style: link, recognizer: _terms),
                const TextSpan(text: ' and '),
                TextSpan(text: 'Privacy Policy', style: link, recognizer: _privacy),
                const TextSpan(text: '. No abusive or objectionable content is allowed.'),
              ]),
            ),
          ),
        ),
      ]),
      if (widget.error)
        Padding(
          padding: const EdgeInsets.only(left: 38, top: 6),
          child: Text('Accept the Terms and Privacy Policy to continue', style: VduoText.caption.copyWith(color: VduoTokens.error)),
        ),
    ]);
  }
}

/// Figma 00h "Invited by" pill.
class _InvitedPill extends StatelessWidget {
  const _InvitedPill({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
      decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(16), border: Border.all(color: t.accentStroke)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        VIcon('user-add', size: 18, color: t.textPrimary),
        const SizedBox(width: 8),
        Text('Invited by $name', style: VduoText.label.copyWith(color: t.accentText)),
      ]),
    );
  }
}
