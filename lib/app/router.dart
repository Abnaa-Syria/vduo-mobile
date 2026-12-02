import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_controller.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/account_created_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/sign_up_screen.dart';
import '../data/models.dart';
import '../features/battles/battle_screen.dart';
import '../features/battles/history_screen.dart';
import '../features/battles/record_screen.dart';
import '../features/battles/rematch_screen.dart';
import '../features/home/trending_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/profile/clip_screen.dart';
import '../features/profile/gallery_screen.dart';
import '../features/profile/invite_badges_screens.dart';
import '../features/profile/profile_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/studio/gift_screens.dart';
import '../features/studio/studio_purchase_screens.dart';
import '../features/studio/studio_screens.dart';
import '../features/upload/entry_screen.dart';
import '../features/upload/upload_flow.dart';
import '../features/wallet/wallet_screens.dart';
import '../features/shell/shell_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/onboarding/splash_screen.dart';
import '../features/onboarding/welcome_screen.dart';
import '../data/providers.dart';

const _publicRoutes = {'/welcome', '/login', '/sign-up', '/forgot-password'};

/// Bridges the auth state to go_router so redirects re-run when it changes.
class _AuthListenable extends ChangeNotifier {
  _AuthListenable(Ref ref) {
    ref.listen(authProvider, (_, _) => notifyListeners());
  }
}

/// Referral code from an invite link that arrived before sign-in state was known.
String? _pendingInvite;

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: _AuthListenable(ref),
    redirect: (context, state) {
      final status = ref.read(authProvider).status;
      // Invite link (https://<api host>/i/<code>): remember the code until we know who's here.
      final invite = RegExp(r'^/i/([A-Za-z0-9]{1,20})/?$').firstMatch(state.uri.path);
      if (invite != null) _pendingInvite = invite.group(1)!.toUpperCase();
      final path = invite != null ? '/i' : state.matchedLocation;
      switch (status) {
        case AuthStatus.loading:
          return path == '/splash' ? null : '/splash';
        case AuthStatus.onboarding:
          return path == '/onboarding' ? null : '/onboarding';
        case AuthStatus.signedOut:
          final code = _pendingInvite;
          if (code != null) {
            _pendingInvite = null;
            return '/sign-up?ref=${Uri.encodeQueryComponent(code)}';
          }
          return _publicRoutes.contains(path) ? null : '/welcome';
        case AuthStatus.signedIn:
          // Purchases off: store, gift sending and cosmetic checkout aren't reachable.
          if (!ref.read(paymentsEnabledProvider) &&
              (path.startsWith('/store') || path == '/gifts' || path == '/gifts/send' || path == '/gifts/review' || path.startsWith('/studio/purchase'))) {
            return '/';
          }
          _pendingInvite = null; // already has an account: an invite link just opens the app
          if (path == '/i') return '/';
          if (ref.read(authProvider).welcome != null) return path == '/account-created' ? null : '/account-created';
          return path == '/splash' || path == '/onboarding' || path == '/account-created' || _publicRoutes.contains(path) ? '/' : null;
      }
    },
    routes: [
      GoRoute(path: '/splash', pageBuilder: (_, _) => const NoTransitionPage(child: SplashScreen())),
      GoRoute(path: '/onboarding', pageBuilder: (_, _) => _fade(const OnboardingScreen())),
      GoRoute(path: '/welcome', pageBuilder: (_, _) => _fade(const WelcomeScreen())),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/account-created', pageBuilder: (_, _) => _fade(const AccountCreatedScreen())),
      // Invite links are resolved in the redirect above; this only keeps the path valid.
      GoRoute(path: '/i/:code', redirect: (_, _) => '/welcome'),
      GoRoute(path: '/sign-up', builder: (_, state) => SignUpScreen(referralCode: state.uri.queryParameters['ref'])),
      GoRoute(path: '/forgot-password', builder: (_, state) => ForgotPasswordScreen(initialEmail: state.extra as String?)),
      GoRoute(path: '/', pageBuilder: (_, _) => _fade(const ShellScreen())),
      GoRoute(path: '/battles/:id', builder: (_, state) => BattleScreen(battleId: state.pathParameters['id']!)),
      GoRoute(path: '/battles/:id/record', builder: (_, state) => RecordScreen(battleId: state.pathParameters['id']!)),
      GoRoute(path: '/upload', pageBuilder: (_, state) => _slideUp(UploadFlowScreen(existingClipId: state.uri.queryParameters['clip']))),
      GoRoute(path: '/entries/:id', builder: (_, state) => EntryScreen(entryId: state.pathParameters['id']!)),
      GoRoute(path: '/history', builder: (_, _) => const HistoryScreen()),
      GoRoute(path: '/rematches/:id', builder: (_, state) => RematchScreen(rematchId: state.pathParameters['id']!)),
      GoRoute(path: '/wallet', builder: (_, state) => WalletScreen(justAdded: state.extra as ({String type, int credits})?)),
      GoRoute(path: '/wallet/history', builder: (_, _) => const TransactionsScreen()),
      GoRoute(path: '/store', builder: (_, state) => StoreScreen(initialTab: state.uri.queryParameters['tab'] == 'challenge' ? 1 : 0, fromBattle: state.uri.queryParameters['from'] == 'battle')),
      GoRoute(path: '/store/review', builder: (_, state) => PurchaseReviewScreen(pack: state.extra! as CreditPack, fromBattle: state.uri.queryParameters['from'] == 'battle')),
      GoRoute(path: '/store/success', builder: (_, state) => PurchaseSuccessScreen(result: state.extra! as PurchaseResult, fromBattle: state.uri.queryParameters['from'] == 'battle')),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(path: '/players/:id', builder: (_, state) => ProfileScreen(playerId: state.pathParameters['id']!)),
      GoRoute(path: '/clips/:id', builder: (_, state) => ClipScreen(clipId: state.pathParameters['id']!, openComments: state.uri.queryParameters['comments'] == '1')),
      GoRoute(path: '/invite', builder: (_, _) => const InviteScreen()),
      GoRoute(path: '/badges', builder: (_, _) => const BadgesScreen()),
      GoRoute(path: '/players/:id/badges', builder: (_, state) => BadgesScreen(playerId: state.pathParameters['id']!)),
      GoRoute(path: '/trending', builder: (_, _) => const TrendingScreen()),
      GoRoute(path: '/gallery', builder: (_, _) => const GalleryScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/studio', builder: (_, _) => const StudioScreen()),
      GoRoute(path: '/studio/frames', builder: (_, _) => const FramesScreen()),
      GoRoute(path: '/studio/frames/:id', builder: (_, state) => FramePreviewScreen(itemId: state.pathParameters['id']!)),
      GoRoute(path: '/studio/themes', builder: (_, _) => const ThemesScreen()),
      GoRoute(path: '/studio/themes/:id', builder: (_, state) => ThemePreviewScreen(itemId: state.pathParameters['id']!)),
      GoRoute(path: '/studio/owned', builder: (_, _) => const OwnedItemsScreen()),
      GoRoute(path: '/studio/purchase/:id', builder: (_, state) => CosmeticPurchaseReviewScreen(itemId: state.pathParameters['id']!, initial: state.extra as Cosmetic?)),
      GoRoute(path: '/studio/purchase/:id/done', builder: (_, state) => CosmeticPurchaseDoneScreen(itemId: state.pathParameters['id']!, initial: state.extra as Cosmetic?)),
      GoRoute(path: '/popularity', builder: (_, _) => const PopularityScreen()),
      GoRoute(path: '/gifts', builder: (_, state) => GiftCatalogScreen(target: GiftTarget.fromQuery(state.uri.queryParameters)!)),
      GoRoute(path: '/gifts/send', builder: (_, state) => SendGiftScreen(gift: state.extra! as GiftItem, target: GiftTarget.fromQuery(state.uri.queryParameters)!)),
      GoRoute(path: '/gifts/review', builder: (_, state) => SendGiftReviewScreen(gift: state.extra! as GiftItem, target: GiftTarget.fromQuery(state.uri.queryParameters)!)),
      GoRoute(path: '/gifts/received', builder: (_, state) => GiftReceivedScreen(info: GiftReceivedInfo.from(state.extra))),
      GoRoute(path: '/settings/blocked', builder: (_, _) => const BlockedPlayersScreen()),
    ],
  );
});

CustomTransitionPage<void> _fade(Widget child) => CustomTransitionPage(
      child: child,
      transitionDuration: const Duration(milliseconds: 350),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
    );

/// Full-screen flows (Upload) rise from the bottom.
CustomTransitionPage<void> _slideUp(Widget child) => CustomTransitionPage(
      child: child,
      transitionDuration: const Duration(milliseconds: 320),
      transitionsBuilder: (_, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      ),
    );
