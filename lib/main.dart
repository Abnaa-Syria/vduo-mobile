import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'core/push/push_controller.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'data/providers.dart';
import 'features/auth/auth_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Screens show their own "Try again"; no silent automatic retries.
  runApp(ProviderScope(retry: (_, _) => null, child: const ValorApp()));
}

class ValorApp extends ConsumerWidget {
  const ValorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A different player (or nobody) is signed in: drop everything loaded for the previous one.
    // Push notifications: start once, then follow whoever is signed in.
    ref.read(pushProvider).init();
    ref.listen(authProvider, (previous, next) {
      if (previous?.welcome != null && next.welcome == null) ref.read(pushProvider).syncWithAuth();
      if (previous?.user?.id == next.user?.id && previous?.status == next.status) return;
      ref.read(pushProvider).syncWithAuth();
      ref.invalidate(walletProvider);
      ref.invalidate(unreadCountProvider);
      ref.invalidate(featuredBattleProvider);
      ref.invalidate(activeBattlesProvider);
      ref.invalidate(trendingClipsProvider);
      ref.invalidate(battleProvider);
      for (final p in [myClipsProvider, myEntriesProvider, historyProvider, rematchesProvider, transactionsProvider, storeProvider, notificationsProvider, entryProvider, rematchProvider]) {
        ref.invalidate(p);
      }
      if (next.status != AuthStatus.signedIn) {
        ref.invalidate(shellTabProvider);
        if (next.status == AuthStatus.signedOut) ref.read(appThemeProvider.notifier).reset();
      }
      ref.invalidate(myProfileProvider);
    });
    // The player's applied theme comes with their profile.
    ref.listen(myProfileProvider, (_, next) {
      // While reloading after a sign-out the provider still holds the previous player's
      // profile; only a signed-in player's own theme may be applied.
      final p = next.value;
      if (p != null && !next.isLoading && ref.read(authProvider).status == AuthStatus.signedIn) {
        ref.read(appThemeProvider.notifier).apply(p.theme);
      }
    });
    final tokens = ref.watch(appThemeProvider);
    final dark = tokens.brightness == Brightness.dark;
    return MaterialApp.router(
      title: 'VALOR',
      debugShowCheckedModeBanner: false,
      theme: buildValorTheme(tokens),
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          statusBarBrightness: dark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        ),
        child: child!,
      ),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
