import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/valor_tokens.dart';
import 'data/providers.dart';
import 'features/auth/auth_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Screens show their own "Try again"; no silent automatic retries.
  runApp(ProviderScope(retry: (_, _) => null, child: const ValorApp()));
}

class ValorApp extends ConsumerWidget {
  const ValorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A different player (or nobody) is signed in: drop everything loaded for the previous one.
    ref.listen(authProvider, (previous, next) {
      if (previous?.user?.id == next.user?.id && previous?.status == next.status) return;
      ref.invalidate(walletProvider);
      ref.invalidate(unreadCountProvider);
      ref.invalidate(featuredBattleProvider);
      ref.invalidate(activeBattlesProvider);
      ref.invalidate(trendingClipsProvider);
      ref.invalidate(battleProvider);
      for (final p in [myClipsProvider, myEntriesProvider, historyProvider, rematchesProvider, transactionsProvider, storeProvider, notificationsProvider, entryProvider, rematchProvider]) {
        ref.invalidate(p);
      }
      if (next.status != AuthStatus.signedIn) ref.invalidate(shellTabProvider);
    });
    return MaterialApp.router(
      title: 'VALOR',
      debugShowCheckedModeBanner: false,
      theme: buildValorTheme(ValorTokens.night),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
