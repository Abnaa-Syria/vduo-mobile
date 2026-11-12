import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_controller.dart';
import 'models.dart';

typedef Json = Map<String, dynamic>;

List<T> _items<T>(Object? data, T Function(Json) parse) =>
    [for (final item in ((data as Map)['items'] as List)) parse((item as Map).cast())];

final gamesProvider = FutureProvider<List<Game>>((ref) async {
  final data = await ref.watch(apiClientProvider).get<List<dynamic>>('/v1/games');
  return [for (final g in data) Game.fromJson((g as Map).cast())];
});

final walletProvider = FutureProvider<Wallet>((ref) async {
  return Wallet.fromJson(await ref.watch(apiClientProvider).get<Json>('/v1/wallet'));
});

final unreadCountProvider = FutureProvider<int>((ref) async {
  final data = await ref.watch(apiClientProvider).get<Json>('/v1/notifications/unread-count');
  return (data['unreadCount'] as num).toInt();
});

/// The battle shown on Home / Arena for a game filter (null = all games). Null when none is live.
final featuredBattleProvider = FutureProvider.family<Battle?, String?>((ref, gameId) async {
  final data = await ref.watch(apiClientProvider).get<Json?>('/v1/battles/featured', query: {'gameId': ?gameId});
  return data == null ? null : Battle.fromJson(data);
});

final activeBattlesProvider = FutureProvider.family<List<Battle>, String?>((ref, gameId) async {
  final data = await ref.watch(apiClientProvider).get<Json>('/v1/battles', query: {'pageSize': 30, 'gameId': ?gameId});
  return _items(data, Battle.fromJson);
});

final battleProvider = FutureProvider.family<Battle, String>((ref, id) async {
  return Battle.fromJson(await ref.watch(apiClientProvider).get<Json>('/v1/battles/$id'));
});

final trendingClipsProvider = FutureProvider.family<List<FeedClip>, String?>((ref, gameId) async {
  final data = await ref.watch(apiClientProvider).get<Json>('/v1/clips', query: {'sort': 'trending', 'pageSize': 10, 'gameId': ?gameId});
  return _items(data, FeedClip.fromJson);
});

/// Selected bottom tab: 0 Home · 1 Battles · 2 Upload · 3 Leaderboard · 4 Profile.
final shellTabProvider = NotifierProvider<ShellTab, int>(ShellTab.new);

class ShellTab extends Notifier<int> {
  @override
  int build() => 0;
  void go(int index) => state = index;
}

/// Refreshes everything that changes after a vote or when coming back to a list.
void refreshBattleData(WidgetRef ref) {
  ref.invalidate(featuredBattleProvider);
  ref.invalidate(activeBattlesProvider);
  ref.invalidate(walletProvider);
}
