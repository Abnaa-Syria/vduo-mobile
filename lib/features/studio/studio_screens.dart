import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/framed_avatar.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_chrome.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import 'studio_widgets.dart';

String _priceFrom(List<Cosmetic> items) {
  final prices = items.where((i) => i.premium && i.priceSar != null).map((i) => double.tryParse(i.priceSar!) ?? 0).toList()..sort();
  return prices.isEmpty ? '' : ' · from SAR ${prices.first.toStringAsFixed(2)}';
}

/// Figma card fill: cardTop → cardBottom with the 0.14 rim (active: violet 1.5px).
BoxDecoration _card(ValorTokens t, {required double radius, bool active = false, Color activeColor = const Color(0xB3B38BFF)}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]),
  border: Border.all(color: active ? activeColor : t.rimStart, width: active ? 1.5 : 1),
);

/// Section heading: title, subtitle 4px below; "See all N" + chevron-right 16 (44 tall).
Widget _section(BuildContext context, String title, String sub, {String? seeAll, String? route}) {
  final t = context.tokens;
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 8, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
              const SizedBox(height: 4),
              Text(sub, style: ValorText.caption.copyWith(color: t.textMuted)),
            ],
          ),
        ),
        if (seeAll != null)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => context.push(route!),
            child: SizedBox(
              height: 44,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(seeAll, style: ValorText.label.copyWith(color: t.accentText)),
                    const SizedBox(width: 2),
                    VIcon('chevron-right', size: 16, color: t.accentText),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Figma 29 — Customization Studio: live preview + frames, the active theme, owned items and avatars.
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
    final activeTheme = themes.value?.where((f) => f.active).firstOrNull ?? themes.value?.where((f) => f.isDefault).firstOrNull;
    final frameStyle = FrameStyle.fromJson(activeFrame?.frameJson ?? profile?.frame);
    final ownedFrames = frames.value?.where((c) => c.owned || c.isFree).length;
    final ownedThemes = themes.value?.where((c) => c.owned || c.isFree).length;

    return PinnedBackPage(
      onRefresh: () async {
        ref.invalidate(cosmeticsProvider);
        ref.invalidate(myProfileProvider);
        await ref.read(cosmeticsProvider('FRAME').future).then((_) {}, onError: (_) {});
      },
      children: [
        const StudioTitle('Customization Studio', subtitle: 'Preview any frame or theme on your own profile before you apply or buy it.'),
        const SizedBox(height: 24),
        // Live preview stage
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            height: 320,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(28)),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: t.rimStart),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset('assets/images/welcome-hero.jpg', fit: BoxFit.cover, alignment: const Alignment(0, -0.2)),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.62, 1], colors: [const Color(0x8C2A1450), t.bg.withValues(alpha: 0.92), t.bg]),
                  ),
                ),
                // Spotlight 240×70 at (58,199).
                Positioned(
                  left: 58,
                  right: 58,
                  top: 199,
                  height: 70,
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: RadialGradient(colors: [(frameStyle?.glow ?? t.accent).withValues(alpha: 0.6), (frameStyle?.glow ?? t.accent).withValues(alpha: 0)])),
                  ),
                ),
                Positioned(
                  left: 13,
                  top: 13,
                  child: GestureDetector(
                    onTap: () => context.push('/studio/themes'),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
                      decoration: BoxDecoration(
                        color: const Color(0x99090811),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0x24F7F3FF)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: activeTheme == null ? t.accent : themeTokensOf(activeTheme).accent,
                              border: Border.all(color: t.onMedia.withValues(alpha: 0.6)),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('Theme · ${activeTheme?.name ?? 'VALOR Night'}', style: ValorText.caption.copyWith(color: t.onMedia)),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 17,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: FramedAvatar(url: profile?.avatarUrl, name: profile?.username ?? '', frame: frameStyle, size: 210, glow: false),
                  ),
                ),
                Positioned(
                  left: 20,
                  right: 16,
                  bottom: 18,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('ACTIVE FRAME', style: ValorText.overline.copyWith(color: t.accentText)),
                            Text(activeFrame?.name ?? '—', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                          ],
                        ),
                      ),
                      if (activeFrame != null) CosmeticBadge(item: activeFrame),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        // Frames
        _section(
          context,
          'Profile Frames',
          frames.value == null
              ? 'Rings around your avatar'
              : '${frames.value!.where((f) => f.isFree).length} free · ${frames.value!.where((f) => f.premium).length} premium${_priceFrom(frames.value!)}',
          seeAll: frames.value == null ? null : 'See all ${frames.value!.length}',
          route: '/studio/frames',
        ),
        SizedBox(
          height: 152,
          child: frames.when(
            skipLoadingOnRefresh: true,
            loading: () => const PageLoading(),
            error: (e, _) => PageError(error: e, onRetry: () => ref.invalidate(cosmeticsProvider('FRAME'))),
            data: (items) => ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => _CompactFrameTile(item: items[i], avatarUrl: profile?.avatarUrl, name: profile?.username ?? ''),
            ),
          ),
        ),
        // Themes: one card for the active theme.
        _section(
          context,
          'App Themes',
          themes.value == null
              ? 'Restyle the whole app'
              : '${themes.value!.where((f) => f.isFree).length} default + ${themes.value!.where((f) => f.premium).length} premium${_priceFrom(themes.value!)}',
          seeAll: themes.value == null ? null : 'See all ${themes.value!.length}',
          route: '/studio/themes',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: themes.when(
            skipLoadingOnRefresh: true,
            loading: () => const Skeleton(height: 224),
            error: (e, _) => PageError(error: e, onRetry: () => ref.invalidate(cosmeticsProvider('THEME'))),
            data: (_) => activeTheme == null ? const SizedBox.shrink() : _ActiveThemeCard(item: activeTheme),
          ),
        ),
        const SizedBox(height: 24),
        // Owned items
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => context.push('/studio/owned'),
              child: Ink(
                height: 72,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: _card(t, radius: 16),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(12)),
                      child: Center(child: VIcon('verify-bold', size: 24, color: t.accentSecondary)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Owned items', style: ValorText.label.copyWith(color: t.textPrimary)),
                          Text(
                            ownedFrames == null || ownedThemes == null
                                ? 'Switch any time'
                                : '$ownedFrames frame${ownedFrames == 1 ? '' : 's'} · $ownedThemes theme${ownedThemes == 1 ? '' : 's'} · switch any time',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ValorText.caption.copyWith(color: t.textMuted),
                          ),
                        ],
                      ),
                    ),
                    VIcon('chevron-right', size: 20, color: t.textMuted),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Avatars (app-only section, kept below the Figma content)
        _section(context, 'Avatars', 'Ready-made profile pictures · free to use'),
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
    );
  }
}

/// Figma 29 active-theme card: 224 tall, the 3-phone fan over the theme's bg, fade, name + Active.
class _ActiveThemeCard extends StatelessWidget {
  const _ActiveThemeCard({required this.item});
  final Cosmetic item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final k = themeTokensOf(item);
    return GestureDetector(
      onTap: () => context.push('/studio/themes'),
      child: Container(
        height: 224,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: k.bg, borderRadius: BorderRadius.circular(28)),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0x4DB38BFF)),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            return Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(center: const Alignment(0, -0.2), radius: 0.8, colors: [k.accent.withValues(alpha: 0.35), k.accent.withValues(alpha: 0)]),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: ThemeFan(tokens: k, width: c.maxWidth, sideTop: 29, centreTop: 17),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 103,
                  height: 121,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0, 0.55, 1],
                        colors: [t.bg.withValues(alpha: 0), t.bg.withValues(alpha: 0.92), t.bg],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  right: 16,
                  bottom: 16,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('ACTIVE · ${item.isDefault ? 'DEFAULT THEME' : 'THEME'}', style: ValorText.overline.copyWith(color: t.accentText)),
                            const SizedBox(height: 4),
                            Text(item.name, style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                          ],
                        ),
                      ),
                      CosmeticBadge(item: item),
                    ],
                  ),
                ),
              ],
            );
          },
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
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: a.active ? t.accentSecondary : t.glassStroke, width: a.active ? 2.5 : 1),
              ),
              child: ClipOval(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    NetImage(a.assetUrl),
                    if (_busy)
                      Container(
                        color: Colors.black45,
                        child: Center(
                          child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: t.onMedia)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            a.active ? 'In use' : a.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ValorText.caption.copyWith(color: a.active ? t.accentText : t.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Figma 29 frame carousel card: 112×152, radius 16, frame 84 at top 7, name, badge.
class _CompactFrameTile extends StatelessWidget {
  const _CompactFrameTile({required this.item, required this.avatarUrl, required this.name});
  final Cosmetic item;
  final String? avatarUrl;
  final String name;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GestureDetector(
      onTap: () => context.push('/studio/frames/${item.id}'),
      child: Container(
        width: 112,
        height: 152,
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 0),
        decoration: _card(t, radius: 16, active: item.active, activeColor: const Color(0x99B38BFF)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: FramedAvatar(url: avatarUrl, name: name, frame: FrameStyle.fromJson(item.frameJson), size: 84, glow: false),
            ),
            const SizedBox(height: 3),
            Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ValorText.label.copyWith(color: t.textPrimary),
            ),
            const SizedBox(height: 4),
            CosmeticBadge(item: item),
          ],
        ),
      ),
    );
  }
}

/// Figma 30 frame card: 171×206, radial glow in the frame's colour, frame 126 at top 7.
class _FrameTile extends StatelessWidget {
  const _FrameTile({required this.item, required this.avatarUrl, required this.name});
  final Cosmetic item;
  final String? avatarUrl;
  final String name;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = FrameStyle.fromJson(item.frameJson);
    final glow = style?.glow ?? t.accent;
    final showPrice = item.premium && !item.owned && item.priceSar != null && item.purchasable;
    return GestureDetector(
      onTap: () => context.push('/studio/frames/${item.id}'),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: _card(t, radius: 20, active: item.active),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(center: const Alignment(0, 0.06), radius: 0.6, colors: [glow.withValues(alpha: 0.28), glow.withValues(alpha: 0)]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 7, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        child: FramedAvatar(url: avatarUrl, name: name, frame: style, size: 126, glow: false),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ValorText.cardTitle.copyWith(color: t.textPrimary),
                        ),
                      ),
                      if (showPrice) Text('SAR ${item.priceSar}', style: ValorText.label.copyWith(color: t.textPrimary)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  CosmeticBadge(item: item),
                ],
              ),
            ),
          ],
        ),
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
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 171 / 206,
      children: [for (final f in items) _FrameTile(item: f, avatarUrl: profile?.avatarUrl, name: profile?.username ?? '')],
    );
    Widget heading(String title, String sub) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
          const SizedBox(height: 4),
          Text(sub, style: ValorText.caption.copyWith(color: t.textMuted)),
        ],
      ),
    );
    return PinnedBackPage(
      children: [
        const StudioTitle('Profile Frames', subtitle: 'Frames sit around your avatar on your profile. Only one can be active at a time.'),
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
    );
  }
}

/// Item name + subtitle (8px below) with the status badge top-aligned on the right.
Widget _itemInfo(BuildContext context, Cosmetic item, String subtitle) {
  final t = context.tokens;
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.name, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
            const SizedBox(height: 8),
            Text(subtitle, style: ValorText.secondary.copyWith(color: t.textSecondary)),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: CosmeticBadge(item: item),
      ),
    ],
  );
}

String _priceText(Cosmetic item) => item.isFree
    ? 'Free'
    : item.owned
    ? 'Owned'
    : (item.priceSar == null ? 'Price pending' : 'SAR ${item.priceSar}');

/// Figma 31a — big preview of one frame on my avatar, with Apply / Buy.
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
    final current = items?.where((i) => i.active).firstOrNull;
    final profile = ref.watch(myProfileProvider).value;
    final top = MediaQuery.paddingOf(context).top;
    if (item == null)
      return Scaffold(
        backgroundColor: t.bg,
        body: items == null ? const PageLoading() : StateMessage(title: 'Frame not available', actionLabel: 'Go back', onAction: () => context.pop()),
      );
    final style = FrameStyle.fromJson(item.frameJson);
    final glow = style?.glow ?? t.accent;
    // Figma stage is 430 tall including a ~44 status bar.
    final stage = top + 386;

    return PinnedBackPage(
      topPadding: 0,
      ambient: false,
      onMedia: true,
      bottom: ActionBar(
        children: [_CosmeticCta(item: item, busy: _busy, onBusy: (b) => setState(() => _busy = b))],
      ),
      children: [
        SizedBox(
          height: stage,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset('assets/images/welcome-hero.jpg', fit: BoxFit.cover, alignment: const Alignment(0, -0.3)),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.55, 1], colors: [glow.withValues(alpha: 0.45), const Color(0xD9090811), t.bg]),
                ),
              ),
              Positioned(
                left: 45,
                right: 45,
                top: stage - 100,
                height: 80,
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: RadialGradient(colors: [glow.withValues(alpha: 0.6), glow.withValues(alpha: 0)])),
                ),
              ),
              Positioned(
                top: top + 48,
                left: 0,
                right: 0,
                child: Center(
                  child: FramedAvatar(url: profile?.avatarUrl, name: profile?.username ?? '', frame: style, size: 268.8, glow: false),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: stage - 50,
                child: Opacity(
                  opacity: 0.7,
                  child: Text(
                    'PREVIEW ON YOUR AVATAR',
                    textAlign: TextAlign.center,
                    style: ValorText.overline.copyWith(color: t.onMedia),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _itemInfo(context, item, item.isFree ? 'Free frame · apply any time' : 'Premium frame'),
              const SizedBox(height: 20),
              Text('ON YOUR PROFILE', style: ValorText.overline.copyWith(color: t.textMuted)),
              const SizedBox(height: 10),
              Container(
                height: 112,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: t.glassStroke),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: 52,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset('assets/images/welcome-hero.jpg', fit: BoxFit.cover, alignment: const Alignment(0.6, -0.6)),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x1A090811), Color(0xE615111F)]),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 5,
                      top: 11,
                      child: FramedAvatar(url: profile?.avatarUrl, name: profile?.username ?? '', frame: style, size: 92.4, glow: false),
                    ),
                    Positioned(
                      left: 111,
                      right: 12,
                      top: 57,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile?.username ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ValorText.cardTitle.copyWith(color: t.textPrimary),
                          ),
                          Text(
                            profile == null || profile.games.isEmpty ? 'VALOR player' : profile.games.map((g) => g.name).join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ValorText.caption.copyWith(color: t.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              DetailsCard(
                rows: [
                  DetailRow('Price', _priceText(item)),
                  DetailRow('Ownership', item.isFree ? 'Everyone' : 'Yours permanently'),
                  DetailRow('Active frame', current == null ? '—' : '${current.name}${current.id == item.id ? '' : ' (current)'}', valueColor: t.accentText),
                ],
              ),
              if (item.premium && !item.owned) ...[const SizedBox(height: 20), const InfoNote('Buying doesn’t apply it automatically. You choose when to switch, and you never pay for it again.')],
            ],
          ),
        ),
      ],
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
    if (item.owned || item.isFree) {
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
    if (!item.purchasable || item.priceSar == null) return const ValorButton(label: 'Price pending', onPressed: null);
    return ValorButton(label: 'Buy · SAR ${item.priceSar}', onPressed: () => buyCosmetic(context, ref, item));
  }
}

/// Theme-authored one-liner, or a fallback built from its properties.
String _themeTagline(Cosmetic it) {
  final tagline = it.metadata?['tagline'];
  if (tagline is String && tagline.isNotEmpty) return tagline;
  return [
    if (it.isDefault) 'Default theme' else if (it.owned) 'Owned' else 'Premium',
    it.appearance == 'light' ? 'light' : 'dark',
    if (it.corners != null) '${it.corners!.toLowerCase()} corners',
  ].join(' · ');
}

/// Figma 32 — all themes as big preview cards.
class ThemesScreen extends ConsumerWidget {
  const ThemesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final async = ref.watch(cosmeticsProvider('THEME'));
    return PinnedBackPage(
      children: [
        const StudioTitle('App Themes', subtitle: 'A theme restyles the whole app — backgrounds, surfaces, buttons and highlights. Only one theme is active at a time.'),
        const SizedBox(height: 24),
        ...async.when(
          loading: () => [const PageLoading()],
          error: (e, _) => [PageError(error: e, onRetry: () => ref.invalidate(cosmeticsProvider('THEME')))],
          data: (items) => [
            for (final it in items)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: GestureDetector(
                  onTap: () => context.push('/studio/themes/${it.id}'),
                  child: Builder(
                    builder: (context) {
                      final k = themeTokensOf(it);
                      final showPrice = it.premium && !it.owned && it.priceSar != null && it.purchasable;
                      return Container(
                        height: 272,
                        clipBehavior: Clip.antiAlias,
                        decoration: _card(t, radius: 24, active: it.active),
                        child: Column(
                          children: [
                            Container(
                              height: 196,
                              color: k.bg,
                              child: LayoutBuilder(
                                builder: (_, c) => Stack(
                                  clipBehavior: Clip.hardEdge,
                                  children: [
                                    Positioned.fill(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: RadialGradient(center: const Alignment(0, -0.3), radius: 0.9, colors: [k.accent.withValues(alpha: 0.35), k.accent.withValues(alpha: 0)]),
                                        ),
                                      ),
                                    ),
                                    Positioned.fill(
                                      child: ClipRect(
                                        child: ThemeFan(tokens: k, width: c.maxWidth),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Container(height: 1, color: const Color(0x1AF7F3FF)),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(17, 0, 16, 0),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            it.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: ValorText.cardTitle.copyWith(color: t.textPrimary),
                                          ),
                                          Text(
                                            _themeTagline(it),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: ValorText.caption.copyWith(color: t.textMuted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        if (showPrice) ...[Text('SAR ${it.priceSar}', style: ValorText.label.copyWith(color: t.textPrimary)), const SizedBox(height: 4)],
                                        CosmeticBadge(item: it),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ],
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
    if (item == null)
      return Scaffold(
        backgroundColor: t.bg,
        body: items == null ? const PageLoading() : StateMessage(title: 'Theme not available', actionLabel: 'Go back', onAction: () => context.pop()),
      );
    final k = themeTokensOf(item);

    return PinnedBackPage(
      topPadding: 0,
      ambient: false,
      bottom: ActionBar(
        children: [_CosmeticCta(item: item, busy: _busy, onBusy: (b) => setState(() => _busy = b))],
      ),
      children: [
        // Stage: 420 tall (incl. status bar), radial accent glow.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(center: const Alignment(0, -0.1), radius: 0.95, colors: [k.accent.withValues(alpha: 0.38), k.accent.withValues(alpha: 0)]),
          ),
          child: Container(
            padding: EdgeInsets.only(top: top + 56, bottom: 36),
            // Melt the glow into the page (under the content) so the stage has no hard bottom edge.
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0.7, 1], colors: [t.bg.withValues(alpha: 0), t.bg]),
            ),
            child: Column(
              children: [
                Text(
                  'PREVIEW · WHOLE APP',
                  textAlign: TextAlign.center,
                  style: ValorText.overline.copyWith(color: t.textSecondary),
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (_, c) {
                    final w = ((c.maxWidth - 32 - 27.2) / 3).clamp(60.0, 110.4);
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final (i, s) in const ['home', 'battle', 'profile'].indexed) ...[
                          if (i > 0) const SizedBox(width: 13.6),
                          Column(
                            children: [
                              ThemeMockup(tokens: k, screen: s, width: w),
                              const SizedBox(height: 11),
                              Text(s[0].toUpperCase() + s.substring(1), style: ValorText.caption.copyWith(color: t.textMuted)),
                            ],
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _itemInfo(
                context,
                item,
                item.isDefault
                    ? 'Default theme · the original app look'
                    : item.isFree
                    ? 'Free theme'
                    : 'Premium theme',
              ),
              const SizedBox(height: 20),
              Text('PALETTE', style: ValorText.overline.copyWith(color: t.textMuted)),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final hex in item.palette)
                    Container(
                      width: 28,
                      height: 28,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hexColor(hex) ?? t.surface,
                        border: Border.all(color: t.glassStrokeStrong),
                      ),
                    ),
                  const Spacer(),
                  if (item.corners != null) Text('Corners · ${item.corners}', style: ValorText.caption.copyWith(color: t.textSecondary)),
                ],
              ),
              const SizedBox(height: 20),
              DetailsCard(
                rows: [
                  DetailRow('Price', _priceText(item)),
                  DetailRow('Ownership', item.isFree ? 'Everyone' : 'Yours permanently'),
                  DetailRow('Active theme', '${current?.name ?? 'VALOR Night'}${current?.id == item.id ? '' : ' (current)'}', valueColor: t.accentText),
                ],
              ),
              if (item.premium && !item.owned) ...[
                const SizedBox(height: 20),
                const InfoNote('Buying doesn’t switch your theme automatically. Apply it when you’re ready — you never pay for it again.'),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
