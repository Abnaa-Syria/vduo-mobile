import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_controller.dart';
import 'models.dart';

typedef Json = Map<String, dynamic>;

List<T> _items<T>(Object? data, T Function(Json) parse) =>
    [for (final item in ((data as Map)['items'] as List)) parse((item as Map).cast())];

/// A random key for write requests that must never run twice (votes, entries, purchases).
String newIdempotencyKey() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

final gameDetailsProvider = FutureProvider<List<GameDetail>>((ref) async {
  final data = await ref.watch(apiClientProvider).get<List<dynamic>>('/v1/games');
  return [for (final g in data) GameDetail.fromJson((g as Map).cast())];
});

final gamesProvider = FutureProvider<List<Game>>((ref) => ref.watch(gameDetailsProvider.future));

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

/// Detail screens load fresh data every time they open (the server changes them: votes, rematches, matches).
final battleProvider = FutureProvider.autoDispose.family<Battle, String>((ref, id) async {
  return Battle.fromJson(await ref.watch(apiClientProvider).get<Json>('/v1/battles/$id'));
});

final trendingClipsProvider = FutureProvider.family<List<FeedClip>, String?>((ref, gameId) async {
  final data = await ref.watch(apiClientProvider).get<Json>('/v1/clips', query: {'sort': 'trending', 'pageSize': 10, 'gameId': ?gameId});
  return _items(data, FeedClip.fromJson);
});

/// My own clips (gallery), including ones waiting for an opponent or in a live battle.
final myClipsProvider = FutureProvider<List<FeedClip>>((ref) async {
  final data = await ref.watch(apiClientProvider).get<Json>('/v1/clips/mine', query: {'pageSize': 50});
  return _items(data, FeedClip.fromJson);
});

// ── Battle entries & history ──

final myEntriesProvider = FutureProvider<List<BattleEntry>>((ref) async {
  final data = await ref.watch(apiClientProvider).get<List<dynamic>>('/v1/battles/entries');
  return [for (final e in data) BattleEntry.fromJson((e as Map).cast())];
});

final entryProvider = FutureProvider.autoDispose.family<BattleEntry, String>((ref, id) async {
  return BattleEntry.fromJson(await ref.watch(apiClientProvider).get<Json>('/v1/battles/entries/$id'));
});

typedef HistoryQuery = ({String? gameId, String? result});

final historyProvider = FutureProvider.family<History, HistoryQuery>((ref, q) async {
  final data = await ref.watch(apiClientProvider).get<Json>('/v1/battles/history', query: {'pageSize': 50, 'gameId': ?q.gameId, 'result': ?q.result});
  final meta = (data['meta'] as Map).cast<String, dynamic>();
  return History(
    stats: HistoryStats.fromJson((data['stats'] as Map).cast()),
    items: _items(data, HistoryItem.fromJson),
    hasMore: (meta['totalPages'] as num) > 1,
  );
});

final rematchesProvider = FutureProvider<List<Rematch>>((ref) async {
  final data = await ref.watch(apiClientProvider).get<List<dynamic>>('/v1/rematches');
  return [for (final r in data) Rematch.fromJson((r as Map).cast())];
});

final rematchProvider = FutureProvider.autoDispose.family<Rematch, String>((ref, id) async {
  return Rematch.fromJson(await ref.watch(apiClientProvider).get<Json>('/v1/rematches/$id'));
});

// ── Wallet & store ──

final transactionsProvider = FutureProvider.family<List<LedgerEntry>, String?>((ref, type) async {
  final data = await ref.watch(apiClientProvider).get<Json>('/v1/wallet/transactions', query: {'pageSize': 100, 'type': ?type});
  return _items(data, LedgerEntry.fromJson);
});

final storeProvider = FutureProvider<StoreCatalog>((ref) async {
  return StoreCatalog.fromJson(await ref.watch(apiClientProvider).get<Json>('/v1/store'));
});

// ── Notifications ──

final notificationsProvider = FutureProvider<List<AppNotification>>((ref) async {
  final data = await ref.watch(apiClientProvider).get<Json>('/v1/notifications', query: {'pageSize': 50});
  return _items(data, AppNotification.fromJson);
});

/// Selected bottom tab: 0 Home · 1 Battles · 2 Upload · 3 Leaderboard · 4 Profile.
final shellTabProvider = NotifierProvider<ShellTab, int>(ShellTab.new);

class ShellTab extends Notifier<int> {
  @override
  int build() => 0;
  void go(int index) => state = index;
}

/// Refreshes everything that changes after a vote, an entry or a purchase.
void refreshBattleData(WidgetRef ref) {
  ref.invalidate(featuredBattleProvider);
  ref.invalidate(activeBattlesProvider);
  ref.invalidate(walletProvider);
  ref.invalidate(myEntriesProvider);
  ref.invalidate(myClipsProvider);
  ref.invalidate(historyProvider);
  ref.invalidate(transactionsProvider);
  ref.invalidate(storeProvider);
  ref.invalidate(unreadCountProvider);
}

// ── Phase 4: profiles, gallery, clip details, leaderboard, blocks ──

final myProfileProvider = FutureProvider<Profile>((ref) async {
  return Profile.fromJson(await ref.watch(apiClientProvider).get<Json>('/v1/me'), mine: true);
});

/// In-app purchases on/off (dashboard setting). Off hides the store, gifts and paid cosmetics.
final paymentsEnabledProvider = Provider<bool>((ref) => ref.watch(myProfileProvider).value?.paymentsEnabled ?? false);

final playerProfileProvider = FutureProvider.autoDispose.family<Profile, String>((ref, id) async {
  return Profile.fromJson(await ref.watch(apiClientProvider).get<Json>('/v1/players/$id'), mine: false);
});

final playerClipsProvider = FutureProvider.autoDispose.family<List<FeedClip>, String>((ref, id) async {
  final data = await ref.watch(apiClientProvider).get<Json>('/v1/players/$id/clips', query: {'pageSize': 50});
  return _items(data, FeedClip.fromJson);
});

/// Badges of a player (null id = me): earned first, then locked.
final badgesProvider = FutureProvider.autoDispose.family<List<BadgeItem>, String?>((ref, id) async {
  final data = await ref.watch(apiClientProvider).get<Json>(id == null ? '/v1/me/badges' : '/v1/players/$id/badges');
  return [
    for (final b in (data['earned'] as List? ?? const [])) BadgeItem.fromJson((b as Map).cast()),
    for (final b in (data['locked'] as List? ?? const [])) BadgeItem.fromJson((b as Map).cast()),
  ];
});

final clipProvider = FutureProvider.autoDispose.family<FeedClip, String>((ref, id) async {
  return FeedClip.fromJson(await ref.watch(apiClientProvider).get<Json>('/v1/clips/$id'));
});

final commentsProvider = FutureProvider.autoDispose.family<List<ClipComment>, String>((ref, clipId) async {
  final data = await ref.watch(apiClientProvider).get<Json>('/v1/clips/$clipId/comments', query: {'pageSize': 100});
  return _items(data, ClipComment.fromJson);
});

final leaderboardProvider = FutureProvider.autoDispose.family<Leaderboard, String>((ref, period) async {
  final data = await ref.watch(apiClientProvider).get<Json>('/v1/leaderboard', query: {'period': period});
  return Leaderboard(
    items: _items(data, LeaderboardRow.fromJson),
    me: data['me'] is Map ? LeaderboardRow.fromJson((data['me'] as Map).cast()) : null,
  );
});

final blocksProvider = FutureProvider.autoDispose<List<BlockedPlayer>>((ref) async {
  final data = await ref.watch(apiClientProvider).get<List<dynamic>>('/v1/me/blocks');
  return [
    for (final b in data)
      BlockedPlayer(player: PlayerSummary.fromJson(((b as Map)['player'] as Map).cast()), blockedAt: DateTime.parse(b['blockedAt'] as String).toLocal()),
  ];
});

/// Friends who joined with my invite link, newest first.
final referralsProvider = FutureProvider.autoDispose<List<Referral>>((ref) async {
  final data = await ref.watch(apiClientProvider).get<List<dynamic>>('/v1/me/referrals');
  return [for (final r in data) Referral.fromJson((r as Map).cast())];
});

// ── Phase 5: customization, gifts, popularity ──

/// Frames, themes or avatars (kind = FRAME | THEME | AVATAR).
final cosmeticsProvider = FutureProvider.family<List<Cosmetic>, String>((ref, kind) async {
  final data = await ref.watch(apiClientProvider).get<List<dynamic>>('/v1/cosmetics', query: {'kind': kind});
  final items = [for (final c in data) Cosmetic.fromJson((c as Map).cast())];
  // Default first, then free, then premium (stable within each group).
  int rank(Cosmetic c) => c.isDefault ? 0 : (c.isFree ? 1 : 2);
  return [for (final r in [0, 1, 2]) ...items.where((c) => rank(c) == r)];
});

final giftCatalogProvider = FutureProvider<List<GiftTier>>((ref) async {
  final data = await ref.watch(apiClientProvider).get<List<dynamic>>('/v1/gifts');
  return [
    for (final t in data)
      GiftTier(
        tier: (t as Map)['tier'] as String,
        items: [for (final g in (t['items'] as List)) GiftItem.fromJson((g as Map).cast(), tier: t['tier'] as String)],
      ),
  ];
});

final popularityProvider = FutureProvider.autoDispose<Popularity>((ref) async {
  return Popularity.fromJson(await ref.watch(apiClientProvider).get<Json>('/v1/me/popularity'));
});
