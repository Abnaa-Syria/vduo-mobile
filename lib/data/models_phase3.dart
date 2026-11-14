part of 'models.dart';

// ───────────── Phase 3: entries, history, rematch, wallet, store, notifications ─────────────

DateTime? _dateOrNull(Object? v) => v == null ? null : DateTime.parse(v as String).toLocal();

/// A battle entry (matchmaking ticket): waiting for an opponent, matched, cancelled or expired.
class BattleEntry {
  const BattleEntry({
    required this.id,
    required this.status,
    required this.clipId,
    required this.weaponClass,
    required this.rank,
    this.battleId,
    required this.createdAt,
    this.matchedAt,
    this.expiresAt,
    required this.game,
  });

  final String id;
  final String status; // QUEUED | MATCHED | CANCELLED | EXPIRED
  final String clipId;
  final String weaponClass;
  final String rank;
  final String? battleId;
  final DateTime createdAt;
  final DateTime? matchedAt;
  final DateTime? expiresAt;
  final Game game;

  bool get waiting => status == 'QUEUED';

  factory BattleEntry.fromJson(Map<String, dynamic> j) => BattleEntry(
        id: j['id'] as String,
        status: j['status'] as String,
        clipId: j['clipId'] as String,
        weaponClass: j['weaponClass'] as String,
        rank: j['rank'] as String,
        battleId: j['battleId'] as String?,
        createdAt: _date(j['createdAt']),
        matchedAt: _dateOrNull(j['matchedAt']),
        expiresAt: _dateOrNull(j['expiresAt']),
        game: Game.fromJson((j['game'] as Map).cast()),
      );
}

/// A game with the battle criteria VALOR sets for it (weapon classes, ranks).
class GameDetail extends Game {
  const GameDetail({required super.id, required super.name, super.slug, this.weaponClasses = const [], this.ranks = const []});

  final List<String> weaponClasses;
  final List<String> ranks;

  factory GameDetail.fromJson(Map<String, dynamic> j) {
    final c = (j['criteria'] as Map?)?.cast<String, dynamic>() ?? const {};
    return GameDetail(
      id: j['id'] as String,
      name: j['name'] as String,
      slug: j['slug'] as String?,
      weaponClasses: [for (final w in (c['weaponClasses'] as List? ?? const [])) '$w'],
      ranks: [for (final r in (c['ranks'] as List? ?? const [])) '$r'],
    );
  }
}

class HistoryStats {
  const HistoryStats({required this.total, required this.won, required this.lost, required this.draws, required this.winRate, required this.votesReceived});

  final int total, won, lost, draws, winRate, votesReceived;

  factory HistoryStats.fromJson(Map<String, dynamic> j) => HistoryStats(
        total: (j['total'] as num).toInt(),
        won: (j['won'] as num).toInt(),
        lost: (j['lost'] as num).toInt(),
        draws: (j['draws'] as num).toInt(),
        winRate: (j['winRate'] as num).toInt(),
        votesReceived: (j['votesReceived'] as num).toInt(),
      );
}

class HistoryItem {
  const HistoryItem({
    required this.id,
    required this.game,
    this.closedAt,
    required this.result,
    required this.mySide,
    required this.myPercent,
    required this.totalVotes,
    this.opponent,
    this.myThumbnailUrl,
    this.opponentThumbnailUrl,
  });

  final String id;
  final Game game;
  final DateTime? closedAt;
  final String result; // WON | LOST | DRAW
  final String mySide;
  final int myPercent;
  final int totalVotes;
  final PlayerSummary? opponent;
  final String? myThumbnailUrl;
  final String? opponentThumbnailUrl;

  factory HistoryItem.fromJson(Map<String, dynamic> j) => HistoryItem(
        id: j['id'] as String,
        game: Game.fromJson((j['game'] as Map).cast()),
        closedAt: _dateOrNull(j['closedAt']),
        result: j['result'] as String,
        mySide: j['mySide'] as String,
        myPercent: (j['myPercent'] as num).toInt(),
        totalVotes: (j['totalVotes'] as num).toInt(),
        opponent: j['opponent'] is Map ? PlayerSummary.fromJson((j['opponent'] as Map).cast()) : null,
        myThumbnailUrl: j['myThumbnailUrl'] as String?,
        opponentThumbnailUrl: j['opponentThumbnailUrl'] as String?,
      );
}

class History {
  const History({required this.stats, required this.items, required this.hasMore});

  final HistoryStats stats;
  final List<HistoryItem> items;
  final bool hasMore;
}

/// Rematch state on a finished battle (participants only).
class RematchState {
  const RematchState({required this.canRequest, this.requestWindowEndsAt, this.requestId, this.requestStatus, this.challengerId, this.newBattleId});

  final bool canRequest;
  final DateTime? requestWindowEndsAt;
  final String? requestId;
  final String? requestStatus;
  final String? challengerId;
  final String? newBattleId;

  factory RematchState.fromJson(Map<String, dynamic> j) {
    final r = (j['request'] as Map?)?.cast<String, dynamic>();
    return RematchState(
      canRequest: j['canRequest'] == true,
      requestWindowEndsAt: _dateOrNull(j['requestWindowEndsAt']),
      requestId: r?['id'] as String?,
      requestStatus: r?['status'] as String?,
      challengerId: r?['challengerId'] as String?,
      newBattleId: r?['battleId'] as String?,
    );
  }
}

class Rematch {
  const Rematch({
    required this.id,
    required this.status,
    required this.originalBattleId,
    this.battleId,
    required this.expiresAt,
    required this.createdAt,
    required this.challenger,
    required this.opponent,
    required this.game,
  });

  final String id;
  final String status; // PENDING | ACCEPTED | DECLINED | EXPIRED | CANCELLED
  final String originalBattleId;
  final String? battleId;
  final DateTime expiresAt;
  final DateTime createdAt;
  final PlayerSummary challenger;
  final PlayerSummary opponent;
  final Game game;

  bool get pending => status == 'PENDING' && expiresAt.isAfter(DateTime.now());

  factory Rematch.fromJson(Map<String, dynamic> j) => Rematch(
        id: j['id'] as String,
        status: j['status'] as String,
        originalBattleId: j['originalBattleId'] as String,
        battleId: j['battleId'] as String?,
        expiresAt: _date(j['expiresAt']),
        createdAt: _date(j['createdAt']),
        challenger: PlayerSummary.fromJson((j['challenger'] as Map).cast()),
        opponent: PlayerSummary.fromJson((j['opponent'] as Map).cast()),
        game: Game.fromJson(((j['originalBattle'] as Map)['game'] as Map).cast()),
      );
}

class LedgerEntry {
  const LedgerEntry({required this.id, required this.type, required this.source, required this.amount, required this.reason, this.note, required this.createdAt, this.count = 1, this.priceSar});

  final String id;
  final String type; // VOTING | CHALLENGE
  final String source; // FREE | PURCHASED
  final int amount;
  final String reason;
  final String? note;
  final DateTime createdAt;

  /// How many ledger rows this one stands for (consecutive free usages are collapsed).
  final int count;
  final String? priceSar;

  /// Folds an older, identical-kind entry into this one (createdAt keeps the latest).
  LedgerEntry merged(LedgerEntry older) => LedgerEntry(
        id: id,
        type: type,
        source: source,
        amount: amount + older.amount,
        reason: reason,
        note: null,
        createdAt: createdAt,
        count: count + older.count,
        priceSar: priceSar,
      );

  factory LedgerEntry.fromJson(Map<String, dynamic> j) => LedgerEntry(
        id: j['id'] as String,
        type: j['type'] as String,
        source: j['source'] as String,
        amount: (j['amount'] as num).toInt(),
        reason: j['reason'] as String,
        note: j['note'] as String?,
        createdAt: _date(j['createdAt']),
        priceSar: (j['priceSar'] ?? (j['purchase'] as Map?)?['priceSar'])?.toString(),
      );
}

class CreditPack {
  const CreditPack({required this.id, required this.type, required this.credits, required this.priceSar, required this.productId});

  final String id;
  final String type; // VOTING | CHALLENGE
  final int credits;
  final String priceSar;
  final String productId;

  factory CreditPack.fromJson(Map<String, dynamic> j) => CreditPack(
        id: j['id'] as String,
        type: j['type'] as String,
        credits: (j['credits'] as num).toInt(),
        priceSar: '${j['priceSar']}',
        productId: j['storeProductId'] as String,
      );
}

class StoreCatalog {
  const StoreCatalog({required this.wallet, required this.voting, required this.challenge});

  final Wallet wallet;
  final List<CreditPack> voting;
  final List<CreditPack> challenge;

  factory StoreCatalog.fromJson(Map<String, dynamic> j) {
    final packs = (j['packs'] as Map).cast<String, dynamic>();
    List<CreditPack> list(String k) => [for (final p in (packs[k] as List)) CreditPack.fromJson((p as Map).cast())];
    return StoreCatalog(wallet: Wallet.fromJson((j['wallet'] as Map).cast()), voting: list('voting'), challenge: list('challenge'));
  }
}

class AppNotification {
  const AppNotification({required this.id, required this.type, required this.title, required this.body, this.data = const {}, this.readAt, required this.createdAt});

  final String id;
  final String type;
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get unread => readAt == null;

  AppNotification markRead() => AppNotification(id: id, type: type, title: title, body: body, data: data, readAt: DateTime.now(), createdAt: createdAt);

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'] as String,
        type: j['type'] as String,
        title: j['title'] as String,
        body: j['body'] as String,
        data: (j['data'] as Map?)?.cast<String, dynamic>() ?? const {},
        readAt: _dateOrNull(j['readAt']),
        createdAt: _date(j['createdAt']),
      );
}
