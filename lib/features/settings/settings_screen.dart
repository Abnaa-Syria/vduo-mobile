import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/framed_avatar.dart';
import '../../ui/screen_header.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_text_field.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';

void _toast(BuildContext context, String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Settings: account, invite, privacy, blocked players, sign out, delete account.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _uploading = false;
  bool? _hideCount; // optimistic toggle

  void _profileChanged() {
    ref.invalidate(myProfileProvider);
    ref.read(authProvider.notifier).refreshProfile().catchError((_) {});
  }

  Future<void> _changePhoto() async {
    final source = await showValorSheet<ImageSource>(
      context,
      builder: (sheet) {
        final t = context.tokens;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHeading(overline: 'Profile photo', title: 'Choose a new photo'),
          const SizedBox(height: 12),
          ListTile(leading: Icon(Icons.photo_library_outlined, color: t.textPrimary), title: Text('Choose from gallery', style: ValorText.label.copyWith(color: t.textPrimary)), onTap: () => Navigator.of(sheet).pop(ImageSource.gallery)),
          ListTile(leading: Icon(Icons.photo_camera_outlined, color: t.textPrimary), title: Text('Take a photo', style: ValorText.label.copyWith(color: t.textPrimary)), onTap: () => Navigator.of(sheet).pop(ImageSource.camera)),
        ]);
      },
    );
    if (source == null) return;
    final XFile? x;
    try {
      x = await ImagePicker().pickImage(source: source, maxWidth: 1024, maxHeight: 1024, imageQuality: 88);
    } catch (_) {
      if (mounted) _toast(context, 'Couldn’t open the photo picker');
      return;
    }
    if (x == null || !mounted) return;
    final ext = x.path.split('.').last.toLowerCase();
    final sub = switch (ext) { 'png' => 'png', 'webp' => 'webp', _ => 'jpeg' };
    setState(() => _uploading = true);
    try {
      final form = FormData.fromMap({'image': await MultipartFile.fromFile(x.path, filename: 'avatar.${sub == 'jpeg' ? 'jpg' : sub}', contentType: DioMediaType('image', sub))});
      await ref.read(apiClientProvider).upload<dynamic>('/v1/me/avatar', form);
      _profileChanged();
      if (mounted) _toast(context, 'Profile photo updated');
    } catch (e) {
      if (mounted) _toast(context, ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _editUsername(Profile p) async {
    final saved = await showValorSheet<bool>(context, builder: (_) => _UsernameSheet(current: p.username));
    if (saved == true) {
      _profileChanged();
      if (mounted) _toast(context, 'Username updated');
    }
  }

  Future<void> _toggleHide(bool hide) async {
    setState(() => _hideCount = hide);
    try {
      await ref.read(apiClientProvider).request<dynamic>('PATCH', '/v1/me', body: {'hideReferralCount': hide});
      ref.invalidate(myProfileProvider);
    } catch (e) {
      if (mounted) {
        setState(() => _hideCount = !hide);
        _toast(context, ApiException.from(e).message);
      }
    }
  }

  Future<void> _logout() async {
    final ok = await showValorSheet<bool>(
      context,
      builder: (sheet) => Column(children: [
        const SheetHeading(overline: 'Sign out', title: 'Sign out of VALOR?', message: 'Your clips, credits and battles stay safe on your account.'),
        const SizedBox(height: 20),
        ValorButton(label: 'Sign out', onPressed: () => Navigator.of(sheet).pop(true)),
        const SizedBox(height: 6),
        ValorButton(label: 'Cancel', variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(sheet).pop(false)),
      ]),
    );
    if (ok == true) await ref.read(authProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(myProfileProvider);
    final p = async.value;
    final bottom = MediaQuery.paddingOf(context).bottom;

    Widget group(String title, List<Widget> rows) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text(title.toUpperCase(), style: ValorText.overline.copyWith(color: t.textMuted))),
            Container(
              decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: t.glassStroke)),
              child: Column(children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 60, color: t.glassStroke),
                  rows[i],
                ],
              ]),
            ),
          ]),
        );
    Widget row(IconData icon, String title, {String? value, VoidCallback? onTap, Color? color, Widget? trailing}) => ListTile(
          onTap: onTap,
          minVerticalPadding: 14,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: (color ?? t.accentSecondary).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 19, color: color ?? t.accentSecondary),
          ),
          title: Text(title, style: ValorText.label.copyWith(color: color ?? t.textPrimary)),
          subtitle: value == null ? null : Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.caption.copyWith(color: t.textSecondary)),
          trailing: trailing ?? (onTap == null ? null : Icon(Icons.chevron_right_rounded, color: t.textMuted)),
        );

    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.only(bottom: bottom + 32),
        children: [
          ScreenHeader(overline: 'Account & privacy', title: 'Settings'),
          if (p == null)
            async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(myProfileProvider)) : const PageLoading()
          else ...[
            // Account card
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: SignatureSurface(
                radius: 26,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 16, 10),
                  child: Row(children: [
                    GestureDetector(
                      onTap: _uploading ? null : _changePhoto,
                      child: Stack(children: [
                        FramedAvatar(url: p.avatarUrl, name: p.username, frame: FrameStyle.fromJson(p.frame), size: 96, glow: false),
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle, border: Border.all(color: t.surface, width: 2)),
                            child: _uploading
                                ? Padding(padding: const EdgeInsets.all(6), child: CircularProgressIndicator(strokeWidth: 2, color: t.onAccent))
                                : Icon(Icons.photo_camera_rounded, size: 15, color: t.onAccent),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                        if (p.email != null) Text(p.email!, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.caption.copyWith(color: t.textSecondary)),
                        const SizedBox(height: 4),
                        Text('Joined ${_monthYear(p.createdAt)}', style: ValorText.caption.copyWith(color: t.textMuted)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
            group('Profile', [
              row(Icons.photo_camera_outlined, 'Change profile photo', onTap: _uploading ? null : _changePhoto),
              row(Icons.alternate_email_rounded, 'Username', value: p.username, onTap: () => _editUsername(p)),
              row(Icons.palette_outlined, 'Customization studio', value: 'Frames, themes and avatars', onTap: () => context.push('/studio')),
              row(Icons.thumb_up_alt_outlined, 'Popularity & gifts', value: '${formatCount(p.popularity)} popularity', onTap: () => context.push('/popularity')),
            ]),
            group('Invite friends', [
              if (p.referralCode != null)
                row(Icons.confirmation_number_outlined, 'Your invite code', value: p.referralCode, onTap: () async {
                  await Clipboard.setData(ClipboardData(text: p.referralCode!));
                  if (context.mounted) _toast(context, 'Invite code copied');
                }, trailing: Icon(Icons.copy_rounded, size: 18, color: t.textMuted)),
              if (p.inviteUrl != null)
                row(Icons.link_rounded, 'Copy invite link', value: p.inviteUrl, onTap: () async {
                  await Clipboard.setData(ClipboardData(text: p.inviteUrl!));
                  if (context.mounted) _toast(context, 'Invite link copied');
                }, trailing: Icon(Icons.copy_rounded, size: 18, color: t.textMuted)),
              row(
                Icons.visibility_off_outlined,
                'Hide invite count',
                value: 'Hidden on your public profile',
                trailing: Switch(value: _hideCount ?? p.hideReferralCount, onChanged: _toggleHide, activeTrackColor: t.accent),
              ),
            ]),
            group('Credits', [
              row(Icons.account_balance_wallet_outlined, 'Wallet', onTap: () => context.push('/wallet')),
              row(Icons.storefront_outlined, 'Credit store', onTap: () => context.push('/store')),
              row(Icons.notifications_none_rounded, 'Notifications', onTap: () => context.push('/notifications')),
            ]),
            group('Privacy & safety', [
              row(Icons.block_rounded, 'Blocked players', onTap: () => context.push('/settings/blocked')),
            ]),
            group('Account', [
              row(Icons.logout_rounded, 'Sign out', onTap: _logout),
              row(Icons.delete_forever_outlined, 'Delete account', color: ValorTokens.error, onTap: () => showValorSheet<void>(context, builder: (_) => const _DeleteAccountSheet())),
            ]),
            const SizedBox(height: 24),
            Center(child: Text('VALOR · v1.0', style: ValorText.caption.copyWith(color: t.textMuted))),
          ],
        ],
      ),
    );
  }
}

String _monthYear(DateTime d) {
  const m = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  return '${m[d.month - 1]} ${d.year}';
}

class _UsernameSheet extends ConsumerStatefulWidget {
  const _UsernameSheet({required this.current});
  final String current;

  @override
  ConsumerState<_UsernameSheet> createState() => _UsernameSheetState();
}

class _UsernameSheetState extends ConsumerState<_UsernameSheet> {
  late final _c = TextEditingController(text: widget.current);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _c.text.trim();
    if (name == widget.current) return Navigator.of(context).pop(false);
    if (name.length < 3 || name.length > 20) {
      setState(() => _error = 'Use 3–20 characters');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).request<dynamic>('PATCH', '/v1/me', body: {'username': name});
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      final err = ApiException.from(e);
      if (mounted) setState(() => _error = err.status == 409 ? 'That username is taken' : err.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SheetHeading(overline: 'Username', title: 'Change your username', message: 'This is how other players see you in battles and on the leaderboard.'),
        const SizedBox(height: 16),
        ValorTextField(
          label: 'Username',
          controller: _c,
          error: _error,
          helper: '3–20 characters',
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          inputFormatters: [LengthLimitingTextInputFormatter(20)],
        ),
        const SizedBox(height: 16),
        ValorButton(label: 'Save', loading: _saving, onPressed: _save),
      ]),
    );
  }
}

class _DeleteAccountSheet extends ConsumerStatefulWidget {
  const _DeleteAccountSheet();

  @override
  ConsumerState<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends ConsumerState<_DeleteAccountSheet> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Enter your password');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).post<dynamic>('/v1/me/delete', body: {'password': _password.text});
      if (!mounted) return;
      Navigator.of(context).pop();
      await ref.read(authProvider.notifier).logout();
    } catch (e) {
      final err = ApiException.from(e);
      if (mounted) setState(() => _error = err.status == 401 || err.code == 'INVALID_CREDENTIALS' ? 'That password isn’t right' : err.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SheetHeading(
          icon: Icon(Icons.warning_amber_rounded, size: 44, color: ValorTokens.error),
          overline: 'Delete account',
          title: 'This can’t be undone',
          message: 'Your profile, clips, comments and remaining credits are removed permanently. Finished battles stay anonymous.',
        ),
        const SizedBox(height: 16),
        ValorTextField(label: 'Password', controller: _password, password: true, error: _error, textInputAction: TextInputAction.done, onSubmitted: (_) => _delete()),
        const SizedBox(height: 16),
        ValorButton(label: 'Delete my account', loading: _busy, onPressed: _delete),
        const SizedBox(height: 6),
        ValorButton(label: 'Keep my account', variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(context).pop()),
      ]),
    );
  }
}

/// Blocked players, with unblock.
class BlockedPlayersScreen extends ConsumerWidget {
  const BlockedPlayersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final async = ref.watch(blocksProvider);
    final items = async.value;
    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
        children: [
          const ScreenHeader(overline: 'Privacy & safety', title: 'Blocked players', subtitle: 'Blocked players can’t see your profile, clips or comments, and you won’t meet them in battles.'),
          const SizedBox(height: 12),
          if (items == null)
            async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(blocksProvider)) : const PageLoading()
          else if (items.isEmpty)
            const StateMessage(icon: Icons.shield_outlined, title: 'No one is blocked', message: 'You can block a player from their profile.')
          else
            for (final b in items)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: t.glassStroke)),
                  child: Row(children: [
                    ValorAvatar(url: b.player.avatarUrl, name: b.player.username, size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(b.player.username, style: ValorText.label.copyWith(color: t.textPrimary)),
                        Text('Blocked ${timeAgo(b.blockedAt).toLowerCase()}', style: ValorText.caption.copyWith(color: t.textMuted)),
                      ]),
                    ),
                    _UnblockButton(player: b.player),
                  ]),
                ),
              ),
        ],
      ),
    );
  }
}

class _UnblockButton extends ConsumerStatefulWidget {
  const _UnblockButton({required this.player});
  final PlayerSummary player;

  @override
  ConsumerState<_UnblockButton> createState() => _UnblockButtonState();
}

class _UnblockButtonState extends ConsumerState<_UnblockButton> {
  bool _busy = false;

  Future<void> _unblock() async {
    setState(() => _busy = true);
    try {
      await ref.read(apiClientProvider).delete<dynamic>('/v1/players/${widget.player.id}/block');
      ref.invalidate(blocksProvider);
      ref.invalidate(trendingClipsProvider);
      ref.invalidate(leaderboardProvider);
      if (mounted) _toast(context, '${widget.player.username} is unblocked');
    } catch (e) {
      if (mounted) _toast(context, ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ValorButton(label: 'Unblock', variant: ValorButtonVariant.secondary, expand: false, loading: _busy, onPressed: _unblock);
}
