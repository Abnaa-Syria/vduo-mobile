import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_controller.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/sign_up_screen.dart';
import '../features/battles/battle_screen.dart';
import '../features/shell/shell_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/onboarding/splash_screen.dart';
import '../features/onboarding/welcome_screen.dart';

const _publicRoutes = {'/welcome', '/login', '/sign-up', '/forgot-password'};

/// Bridges the auth state to go_router so redirects re-run when it changes.
class _AuthListenable extends ChangeNotifier {
  _AuthListenable(Ref ref) {
    ref.listen(authProvider, (_, _) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: _AuthListenable(ref),
    redirect: (context, state) {
      final status = ref.read(authProvider).status;
      final path = state.matchedLocation;
      switch (status) {
        case AuthStatus.loading:
          return path == '/splash' ? null : '/splash';
        case AuthStatus.onboarding:
          return path == '/onboarding' ? null : '/onboarding';
        case AuthStatus.signedOut:
          return _publicRoutes.contains(path) ? null : '/welcome';
        case AuthStatus.signedIn:
          return path == '/splash' || path == '/onboarding' || _publicRoutes.contains(path) ? '/' : null;
      }
    },
    routes: [
      GoRoute(path: '/splash', pageBuilder: (_, _) => const NoTransitionPage(child: SplashScreen())),
      GoRoute(path: '/onboarding', pageBuilder: (_, _) => _fade(const OnboardingScreen())),
      GoRoute(path: '/welcome', pageBuilder: (_, _) => _fade(const WelcomeScreen())),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/sign-up', builder: (_, state) => SignUpScreen(referralCode: state.uri.queryParameters['ref'])),
      GoRoute(path: '/forgot-password', builder: (_, state) => ForgotPasswordScreen(initialEmail: state.extra as String?)),
      GoRoute(path: '/', pageBuilder: (_, _) => _fade(const ShellScreen())),
      GoRoute(path: '/battles/:id', builder: (_, state) => BattleScreen(battleId: state.pathParameters['id']!)),
    ],
  );
});

CustomTransitionPage<void> _fade(Widget child) => CustomTransitionPage(
      child: child,
      transitionDuration: const Duration(milliseconds: 350),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
    );
