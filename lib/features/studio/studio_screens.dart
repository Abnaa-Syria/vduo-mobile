import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/framed_avatar.dart';
import '../../ui/screen_header.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import 'studio_widgets.dart';

String _priceFrom(List<Cosmetic> items) {
  final prices = items.where((i) => i.premium && i.priceSar != null).map((i) => double.tryParse(i.priceSar!) ?? 0).toList()..sort();
  return prices.isEmpty ? '' : ' · from SAR ${prices.first.toStringAsFixed(2)}';
}

/// Figma 29 — Customization Studio: live preview + frames, themes and avatars.
class StudioScreen extends ConsumerWidget {
  const StudioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final profile = ref.watch(myProfileProvider).value;
    final frames = ref.watch(cosmeticsProvider('FRAME'));
    final themes = ref.watch(cosmeticsProvider('THEME'));
    final avatars = ref.watch(cosmeticsProvider('AVATAR'));
    final activeFrame = frames.value?.where((f) => f.active).firstOrNull;
    final activeTheme = themes.value?.where((f) => f.active).firstOrNull;
    final frameStyle = FrameStyle.fromJson(activeFrame?.frameJson ?? profile?.frame);

    Widget section(String title, String sub, String? seeAll, String? route) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 26, 8, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                const SizedBox(height: 2),
                Text(sub, style: ValorText.caption.copyWith(color: t.textMuted)),
              ]),
            ),
            if (seeAll != null)
              TextButton(
                onPressed: () => context.push(route!),
                child: Row(mainAxisSize: MainAxisSize.min, children: [Text(seeAll, style: ValorText.label.copyWith(color: t.accentText)), Icon(Icons.chevron_right_rounded, size: 18, color: t.accentText)]),
              ),
          ]),
        );

    return Scaffold(
      backgroundColor: t.bg,
      body: RefreshIndicator(
        color: t.accentSecondary,
        backgroundColor: t.surfaceRaised,
        onRefresh: () async {
          ref.invalidate(cosmeticsProvider);
          ref.invalidate(myProfileProvider);
          await ref.read(cosmeticsProvider('FRAME').future).then((_) {}, onError: (_) {});
        },
        child: ListView(
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 32),
          children: [
            const ScreenHeader(title: 'Customization Studio', subtitle: 'Preview any frame or theme on your own profile before you apply or buy it.'),
            const SizedBox(height: 18),
            // Live preview stage
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                height: 320,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), border: Border.all(color: t.glassStroke)),
                child: Stack(fit: StackFit.expand, children: [
                  Image.asset('assets/images/welcome-hero.jpg', fit: BoxFit.cover, alignment: const Alignment(0, -0.2)),
                  DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.bg.withValues(alpha: 0.55), t.bg.withValues(alpha: 0.7), t.bg.withValues(alpha: 0.95)]))),
                  Positioned(
                    left: 60,
                    right: 60,
                    bottom: 70,
                    height: 70,
                    child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: (frameStyle?.glow ?? t.accent).withValues(alpha: 0.55), blurRadius: 60, spreadRadius: 10)])),
                  ),
                  Positioned(
                    left: 14,
                    top: 14,
                    child: GestureDetector(
                      onTap: () => context.push('/studio/themes'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: t.glassBar, borderRadius: BorderRadius.circular(12), border: Border.all(color: t.glassStroke)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: t.accent, border: Border.all(color: t.onMedia.withValues(alpha: 0.6)))),
                          const SizedBox(width: 6),
                          Text('Theme · ${activeTheme?.name ?? 'VALOR Night'}', style: ValorText.caption.copyWith(color: t.onMedia)),
                        ]),
                      ),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0, -0.35),
                    child: FramedAvatar(url: profile?.avatarUrl, name: profile?.username ?? '', frame: frameStyle, size: 190),
                  ),
                  Positioned(
                    left: 20,
                    right: 16,
                    bottom: 18,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('ACTIVE FRAME', style: ValorText.overline.copyWith(color: t.accentText)),
                          Text(activeFrame?.name ?? '—', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                        ]),
                      ),
                      if (activeFrame != null) CosmeticBadge(item: activeFrame),
                    ]),
                  ),
                ]),
              ),
            ),
            // Frames
            section('Profile Frames', frames.value == null ? 'Rings around your avatar' : '${frames.value!.where((f) => f.isFree).length} free · ${frames.value!.where((f) => f.premium).length} premium${_priceFrom(frames.value!)}',
                frames.value == null ? null : 'See all ${frames.value!.length}', '/studio/frames'),
            SizedBox(
              height: 168,
              child: frames.when(
                skipLoadingOnRefresh: true,
                loading: () => const PageLoading(),
                error: (e, _) => PageError(error: e, onRetry: () => ref.invalidate(cosmeticsProvider('FRAME'))),
                data: (items) => ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => SizedBox(width: 124, child: _FrameTile(item: items[i], avatarUrl: profile?.avatarUrl, name: profile?.username ?? '', compact: true)),
                ),
              ),
            ),
            // Themes
            section('App Themes', themes.value == null ? 'Restyle the whole app' : '${themes.value!.where((f) => f.isFree).length} default + ${themes.value!.where((f) => f.premium).length} premium${_priceFrom(themes.value!)}',
                themes.value == null ? null : 'See all ${themes.value!.length}', '/studio/themes'),
            SizedBox(
              height: 238,
              child: themes.when(
                skipLoadingOnRefresh: true,
                loading: () => const PageLoading(),
                error: (e, _) => PageError(error: e, onRetry: () => ref.invalidate(cosmeticsProvider('THEME'))),
                data: (items) => ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final it = items[i];
                    final k = ValorTokens.fromJson(it.themeTokens, appearance: it.appearance);
                    return GestureDetector(
                      onTap: () => context.push('/studio/themes/${it.id}'),
                      child: Container(
                        width: 150,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: it.active ? t.accentStroke : t.glassStroke, width: it.active ? 1.5 : 1),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: Container(
                              width: double.infinity,
                              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [k.accent.withValues(alpha: 0.45), k.bg])),
                              alignment: Alignment.bottomCenter,
                              clipBehavior: Clip.antiAlias,
                              child: Transform.translate(offset: const Offset(0, 26), child: ThemeMockup(tokens: k, width: 76)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.textPrimary)),
                          const SizedBox(height: 4),
                          CosmeticBadge(item: it, showPrice: true),
                        ]),
                      ),
                    );
                  },
                ),
              ),
            ),
            // Avatars
            section('Avatars', 'Ready-made profile pictures · free to use', null, null),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: avatars.when(
                skipLoadingOnRefresh: true,
                loading: () => const PageLoading(),
                error: (e, _) => PageError(error: e, onRetry: () => ref.invalidate(cosmeticsProvider('AVATAR'))),
                data: (items) => GridView.count(
                  crossAxisCount: 4,
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.8,
                  children: [for (final a in items) _AvatarTile(item: a)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AvatarTile extends ConsumerStatefulWidget {
  const _AvatarTile({required this.item});
  final Cosmetic item;

  @override
  ConsumerState<_AvatarTile> createState() => _AvatarTileState();
}

class _AvatarTileState extends ConsumerState<_AvatarTile> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final a = widget.item;
    return GestureDetector(
      onTap: a.active || _busy
          ? null
          : () async {
              setState(() => _busy = true);
              await applyCosmetic(context, ref, a);
              if (mounted) setState(() => _busy = false);
            },
      child: Column(children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: a.active ? t.accentSecondary : t.glassStroke, width: a.active ? 2.5 : 1)),
            child: ClipOval(
              child: Stack(fit: StackFit.expand, children: [
                NetImage(a.assetUrl),
                if (_busy) Container(color: Colors.black45, child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: t.onMedia)))),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(a.active ? 'In use' : a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.caption.copyWith(color: a.active ? t.accentText : t.textSecondary)),
      ]),
    );
  }
}

class _FrameTile extends StatelessWidget {
  const _FrameTile({required this.item, required this.avatarUrl, required this.name, this.compact = false});
  final Cosmetic item;
  final String? avatarUrl;
  final String name;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = FrameStyle.fromJson(item.frameJson);
    return GestureDetector(
      onTap: () => context.push('/studio/frames/${item.id}'),
      child: Container(
        padding: EdgeInsets.all(compact ? 10 : 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.surfaceRaised, t.surface]),
          border: Border.all(color: item.active ? t.accentSecondary : t.glassStroke, width: item.active ? 1.5 : 1),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Center(child: FramedAvatar(url: avatarUrl, name: name, frame: style, size: compact ? 84 : 120))),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.cardTitle.copyWith(color: t.textPrimary))),
            if (!compact && item.premium && !item.owned && item.priceSar != null) Text('SAR ${item.priceSar}', style: ValorText.label.copyWith(color: t.textPrimary)),
          ]),
          const SizedBox(height: 6),
          CosmeticBadge(item: item),
        ]),
      ),
    );
  }
}

/// Figma 30 — all frames, free then premium.
class FramesScreen extends ConsumerWidget {
  const FramesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final async = ref.watch(cosmeticsProvider('FRAME'));
    final profile = ref.watch(myProfileProvider).value;
    Widget grid(List<Cosmetic> items) => GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.82,
          children: [for (final f in items) _FrameTile(item: f, avatarUrl: profile?.avatarUrl, name: profile?.username ?? '')],
        );
    Widget heading(String title, String sub) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
            Text(sub, style: ValorText.caption.copyWith(color: t.textMuted)),
          ]),
        );
    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
        children: [
          const ScreenHeader(title: 'Profile Frames', subtitle: 'Frames sit around your avatar on your profile. Only one can be active at a time.'),
          ...async.when(
            loading: () => [const PageLoading()],
            error: (e, _) => [PageError(error: e, onRetry: () => ref.invalidate(cosmeticsProvider('FRAME')))],
            data: (items) => [
              heading('Free', 'Available to everyone · apply any time'),
              grid(items.where((f) => f.isFree).toList()),
              if (items.any((f) => f.premium)) ...[
                heading('Premium', '${_priceFrom(items).isEmpty ? 'Premium frames' : _priceFrom(items).substring(3).replaceFirst('from', 'From')} · yours permanently once bought'),
                grid(items.where((f) => f.premium).toList()),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Figma 31 — big preview of one frame on my avatar, with Apply / Buy.
class FramePreviewScreen extends ConsumerStatefulWidget {
  const FramePreviewScreen({super.key, required this.itemId});
  final String itemId;

  @override
  ConsumerState<FramePreviewScreen> createState() => _FramePreviewScreenState();
}

class _FramePreviewScreenState extends ConsumerState<FramePreviewScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final items = ref.watch(cosmeticsProvider('FRAME')).value;
    final item = items?.where((i) => i.id == widget.itemId).firstOrNull;
    final profile = ref.watch(myProfileProvider).value;
    final top = MediaQuery.paddingOf(context).top;
    if (item == null) return Scaffold(backgroundColor: t.bg, body: items == null ? const PageLoading() : StateMessage(title: 'Frame not available', actionLabel: 'Go back', onAction: () => context.pop()));
    final style = FrameStyle.fromJson(item.frameJson);
    final glow = style?.glow ?? t.accent;

    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: top + 370,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset('assets/images/welcome-hero.jpg', fit: BoxFit.cover, alignment: const Alignment(0, -0.3)),
              DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [glow.withValues(alpha: 0.28), t.bg.withValues(alpha: 0.75), t.bg]))),
              Positioned(left: 80, right: 80, bottom: 70, height: 50, child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: glow.withValues(alpha: 0.6), blurRadius: 60, spreadRadius: 16)]))),
              Positioned(top: top + 4, left: 6, child: IconButton(onPressed: () => context.pop(), icon: Icon(Icons.chevron_left_rounded, color: t.onMedia, size: 30), tooltip: 'Back')),
              Align(alignment: const Alignment(0, 0.05), child: FramedAvatar(url: profile?.avatarUrl, name: profile?.username ?? '', frame: style, size: 230)),
              Positioned(left: 0, right: 0, bottom: 20, child: Text('PREVIEW ON YOUR AVATAR', textAlign: TextAlign.center, style: ValorText.overline.copyWith(color: t.textSecondary))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(item.name, style: ValorText.screenTitle.copyWith(color: t.textPrimary))),
                CosmeticBadge(item: item),
              ]),
              const SizedBox(height: 4),
              Text(item.isFree ? 'Free frame · apply any time' : 'Premium frame', style: ValorText.secondary.copyWith(color: t.textSecondary)),
              const SizedBox(height: 20),
              Text('ON YOUR PROFILE', style: ValorText.overline.copyWith(color: t.textMuted)),
              const SizedBox(height: 8),
              Container(
                height: 104,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: t.glassStroke)),
                child: Stack(fit: StackFit.expand, children: [
                  Image.asset('assets/images/welcome-hero.jpg', fit: BoxFit.cover, alignment: const Alignment(0.6, -0.6)),
                  Container(color: t.bg.withValues(alpha: 0.72)),
                  Row(children: [
                    const SizedBox(width: 8),
                    FramedAvatar(url: profile?.avatarUrl, name: profile?.username ?? '', frame: style, size: 92, glow: false),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(profile?.username ?? '', style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
                        Text(profile == null || profile.games.isEmpty ? 'VALOR player' : profile.games.map((g) => g.name).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.caption.copyWith(color: t.textSecondary)),
                      ]),
                    ),
                  ]),
                ]),
              ),
              if (item.premium && !item.owned) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: t.glassStroke)),
                  child: Row(children: [
                    Expanded(child: Text('Price', style: ValorText.secondary.copyWith(color: t.textSecondary))),
                    Text(item.priceSar == null ? 'Coming soon' : 'SAR ${item.priceSar}', style: ValorText.label.copyWith(color: t.textPrimary)),
                  ]),
                ),
              ],
            ]),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: _CosmeticCta(item: item, busy: _busy, onBusy: (b) => setState(() => _busy = b)),
        ),
      ),
    );
  }
}

class _CosmeticCta extends ConsumerWidget {
  const _CosmeticCta({required this.item, required this.busy, required this.onBusy});
  final Cosmetic item;
  final bool busy;
  final ValueChanged<bool> onBusy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = item.kind == 'THEME' ? 'theme' : 'frame';
    if (item.active) return ValorButton(label: 'Your active $kind', onPressed: null);
    if (item.owned) {
      return ValorButton(
        label: 'Apply $kind',
        loading: busy,
        onPressed: () async {
          onBusy(true);
          await applyCosmetic(context, ref, item);
          onBusy(false);
        },
      );
    }
    if (!item.purchasable) return const ValorButton(label: 'Coming soon', onPressed: null);
    return ValorButton(label: 'Buy · SAR ${item.priceSar}', onPressed: () => buyCosmetic(context, ref, item));
  }
}

/// Figma 32 — all themes as big preview cards.
class ThemesScreen extends ConsumerWidget {
  const ThemesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final async = ref.watch(cosmeticsProvider('THEME'));
    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
        children: [
          const ScreenHeader(title: 'App Themes', subtitle: 'A theme restyles the whole app — backgrounds, surfaces, buttons and highlights. Only one theme is active at a time.'),
          const SizedBox(height: 16),
          ...async.when(
            loading: () => [const PageLoading()],
            error: (e, _) => [PageError(error: e, onRetry: () => ref.invalidate(cosmeticsProvider('THEME')))],
            data: (items) => [
              for (final it in items)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: GestureDetector(
                    onTap: () => context.push('/studio/themes/${it.id}'),
                    child: Builder(builder: (context) {
                      final k = ValorTokens.fromJson(it.themeTokens, appearance: it.appearance);
                      return Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: it.active ? t.accentSecondary : t.glassStroke, width: it.active ? 1.5 : 1)),
                        child: Column(children: [
                          Container(
                            height: 190,
                            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [k.accent.withValues(alpha: 0.5), k.bg])),
                            child: ClipRect(
                              child: OverflowBox(
                                maxHeight: 260,
                                alignment: Alignment.topCenter,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 22),
                                  child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Padding(padding: const EdgeInsets.only(top: 18), child: Transform.rotate(angle: -0.06, child: ThemeMockup(tokens: k, screen: 'battle', width: 96))),
                                    const SizedBox(width: 6),
                                    ThemeMockup(tokens: k, width: 106),
                                    const SizedBox(width: 6),
                                    Padding(padding: const EdgeInsets.only(top: 18), child: Transform.rotate(angle: 0.06, child: ThemeMockup(tokens: k, screen: 'profile', width: 96))),
                                  ]),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
                            child: Row(children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(it.name, style: ValorText.cardTitle.copyWith(color: t.textPrimary, fontWeight: FontWeight.w700)),
                                  Text(
                                    [if (it.isDefault) 'Default theme' else if (it.owned) 'Owned' else 'Premium', it.appearance == 'light' ? 'light' : 'dark', if (it.corners != null) '${it.corners!.toLowerCase()} corners'].join(' · '),
                                    style: ValorText.caption.copyWith(color: t.textMuted),
                                  ),
                                ]),
                              ),
                              CosmeticBadge(item: it, showPrice: true),
                            ]),
                          ),
                        ]),
                      );
                    }),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Figma 33 — the whole app (Home, Battle, Profile) in one theme, with palette and price.
class ThemePreviewScreen extends ConsumerStatefulWidget {
  const ThemePreviewScreen({super.key, required this.itemId});
  final String itemId;

  @override
  ConsumerState<ThemePreviewScreen> createState() => _ThemePreviewScreenState();
}

class _ThemePreviewScreenState extends ConsumerState<ThemePreviewScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final items = ref.watch(cosmeticsProvider('THEME')).value;
    final item = items?.where((i) => i.id == widget.itemId).firstOrNull;
    final current = items?.where((i) => i.active).firstOrNull;
    final top = MediaQuery.paddingOf(context).top;
    if (item == null) return Scaffold(backgroundColor: t.bg, body: items == null ? const PageLoading() : StateMessage(title: 'Theme not available', actionLabel: 'Go back', onAction: () => context.pop()));
    final k = ValorTokens.fromJson(item.themeTokens, appearance: item.appearance);
    Widget row(String a, String b, {Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [Expanded(child: Text(a, style: ValorText.secondary.copyWith(color: t.textSecondary))), Text(b, style: ValorText.label.copyWith(color: color ?? t.textPrimary))]),
        );

    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: EdgeInsets.only(top: top + 4, bottom: 18),
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [k.accent.withValues(alpha: 0.35), t.bg])),
            child: Column(children: [
              Row(children: [
                IconButton(onPressed: () => context.pop(), icon: Icon(Icons.chevron_left_rounded, color: t.textPrimary, size: 30), tooltip: 'Back'),
                Expanded(child: Text('PREVIEW · WHOLE APP', textAlign: TextAlign.center, style: ValorText.overline.copyWith(color: t.textSecondary))),
                const SizedBox(width: 48),
              ]),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (final s in const ['home', 'battle', 'profile'])
                  Column(children: [
                    ThemeMockup(tokens: k, screen: s, width: 108),
                    const SizedBox(height: 10),
                    Text(s[0].toUpperCase() + s.substring(1), style: ValorText.secondary.copyWith(color: t.textSecondary)),
                  ]),
              ]),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text(item.name, style: ValorText.screenTitle.copyWith(color: t.textPrimary))), CosmeticBadge(item: item)]),
              const SizedBox(height: 4),
              Text(item.isDefault ? 'Default theme · the original app look' : item.isFree ? 'Free theme' : 'Premium theme', style: ValorText.secondary.copyWith(color: t.textSecondary)),
              const SizedBox(height: 20),
              Text('PALETTE', style: ValorText.overline.copyWith(color: t.textMuted)),
              const SizedBox(height: 10),
              Row(children: [
                for (final hex in item.palette)
                  Container(
                    width: 34,
                    height: 34,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: hexColor(hex) ?? t.surface, border: Border.all(color: t.glassStrokeStrong)),
                  ),
                const Spacer(),
                if (item.corners != null) Text('Corners · ${item.corners}', style: ValorText.caption.copyWith(color: t.textSecondary)),
              ]),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: t.glassStroke)),
                child: Column(children: [
                  row('Price', item.isFree ? 'Free' : item.owned ? 'Owned' : (item.priceSar == null ? 'Coming soon' : 'SAR ${item.priceSar}')),
                  Divider(height: 1, color: t.glassStroke),
                  row('Ownership', item.isFree ? 'Everyone' : 'Yours permanently'),
                  Divider(height: 1, color: t.glassStroke),
                  row('Active theme', '${current?.name ?? 'VALOR Night'}${current?.id == item.id ? '' : ' (current)'}', color: t.accentText),
                ]),
              ),
              const SizedBox(height: 24),
            ]),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: _CosmeticCta(item: item, busy: _busy, onBusy: (b) => setState(() => _busy = b)),
        ),
      ),
    );
  }
}
