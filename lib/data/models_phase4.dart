part of 'models.dart';

// ───────────── Phase 4: profiles, badges, comments, leaderboard ─────────────

class BattleStats {
  const BattleStats({required this.total, required this.won, required this.lost, required this.draws, required this.winRate, required this.votesReceived});
  final int total, won, lost, draws, winRate, votesReceived;

  factory BattleStats.fromJson(Map<String, dynamic>? j) => BattleStats(
    total: (j?['total'] as num?)?.toInt() ?? 0,
    won: (j?['won'] as num?)?.toInt() ?? 0,
    lost: (j?['lost'] as num?)?.toInt() ?? 0,
    draws: (j?['draws'] as num?)?.toInt() ?? 0,
    winRate: (j?['winRate'] as num?)?.toInt() ?? 0,
    votesReceived: (j?['votesReceived'] as num?)?.toInt() ?? 0,
  );
}

/// /v1/me (mine = true) or /v1/players/:id.
class Profile {
  const Profile({
    required this.id,
    required this.username,
    this.email,
    this.avatarUrl,
    this.bannerUrl,
    required this.popularity,
    required this.createdAt,
    this.frame,
    this.theme,
    required this.games,
    required this.battles,
    this.giftsReceived,
    this.friendsJoined,
    this.inviteUrl,
    this.referralCode,
    this.hideReferralCount = true,
    this.hideGiftCollection = false,
    this.paymentsEnabled = false,
    this.referralPoints,
    this.referralPointsEarned,
    required this.mine,
  });

  final String id;
  final String username;
  final String? email;
  final String? avatarUrl;
  final String? bannerUrl;
  final int popularity;
  final DateTime createdAt;
  final Map<String, dynamic>? frame;

  /// Only on my own profile: the applied app theme ({id, slug, name, metadata}).
  final Map<String, dynamic>? theme;
  final List<Game> games;
  final BattleStats battles;

  /// Null when hidden or not shared with this viewer.
  final int? giftsReceived;
  final int? friendsJoined;
  final String? inviteUrl;
  final String? referralCode;
  final bool hideReferralCount;

  /// Mine only: hide my gifts & stickers collection from other players.
  final bool hideGiftCollection;

  /// Server switch: while false the store, gifts and paid cosmetics are hidden.
  final bool paymentsEnabled;

  /// Mine only: popularity per friend who joins, and earned so far.
  final int? referralPoints;
  final int? referralPointsEarned;
  final bool mine;

  factory Profile.fromJson(Map<String, dynamic> j, {required bool mine}) => Profile(
    id: j['id'] as String,
    username: j['username'] as String,
    email: j['email'] as String?,
    avatarUrl: j['avatarUrl'] as String?,
    bannerUrl: j['bannerUrl'] as String?,
    popularity: (j['popularity'] as num?)?.toInt() ?? 0,
    createdAt: _date(j['createdAt']),
    frame: (j['activeFrame'] as Map?)?.cast<String, dynamic>(),
    theme: (j['activeTheme'] as Map?)?.cast<String, dynamic>(),
    games: [for (final g in (j['games'] as List? ?? const [])) Game.fromJson((g as Map).cast())],
    battles: BattleStats.fromJson((j['battles'] as Map?)?.cast()),
    giftsReceived: (j['giftsReceived'] as num?)?.toInt(),
    friendsJoined: (j['friendsJoined'] as num?)?.toInt(),
    inviteUrl: j['inviteUrl'] as String?,
    referralCode: j['referralCode'] as String?,
    hideReferralCount: j['hideReferralCount'] != false,
    hideGiftCollection: j['hideGiftCollection'] == true,
    paymentsEnabled: j['paymentsEnabled'] == true,
    referralPoints: (j['referralPoints'] as num?)?.toInt(),
    referralPointsEarned: (j['referralPointsEarned'] as num?)?.toInt(),
    mine: mine,
  );
}

class BadgeItem {
  const BadgeItem({required this.id, required this.name, this.description, this.iconUrl, this.earnedAt, this.rule, this.metric, this.pending = false});
  final String id;
  final String name;
  final String? description;
  final String? iconUrl;
  final DateTime? earnedAt;
  final String? rule;

  /// battlesWon | battlesPlayed | gamesPlayed | clipsPublished (null = manual / pending).
  final String? metric;
  final bool pending;

  bool get earned => earnedAt != null;

  factory BadgeItem.fromJson(Map<String, dynamic> j) {
    final c = (j['criteria'] as Map?)?.cast<String, dynamic>();
    const metrics = {'battlesWon': 'Win {n} battle', 'battlesPlayed': 'Play {n} battle', 'gamesPlayed': 'Battle in {n} game', 'clipsPublished': 'Publish {n} clip'};
    String? rule;
    if (c != null && metrics.containsKey(c['metric'])) {
      final n = (c['min'] as num).toInt();
      rule = '${metrics[c['metric']]!.replaceAll('{n}', '$n')}${n == 1 ? '' : 's'}';
    } else if (j['isCriteriaPending'] == true) {
      rule = 'Awarded by Vduo';
    }
    return BadgeItem(
      id: j['id'] as String,
      name: j['name'] as String,
      description: j['description'] as String?,
      iconUrl: j['iconUrl'] as String?,
      earnedAt: _dateOrNull(j['earnedAt']),
      rule: rule,
      metric: c?['metric'] as String?,
      pending: j['isCriteriaPending'] == true,
    );
  }
}

class ClipComment {
  const ClipComment({required this.id, required this.body, required this.createdAt, required this.user, required this.isMine, this.likesCount = 0, this.likedByMe = false});
  final String id;
  final String body;
  final DateTime createdAt;
  final PlayerSummary user;
  final bool isMine;
  final int likesCount;
  final bool likedByMe;

  factory ClipComment.fromJson(Map<String, dynamic> j) => ClipComment(
    id: j['id'] as String,
    body: j['body'] as String,
    createdAt: _date(j['createdAt']),
    user: PlayerSummary.fromJson((j['user'] as Map).cast()),
    isMine: j['isMine'] == true,
    likesCount: (j['likesCount'] as num?)?.toInt() ?? 0,
    likedByMe: j['likedByMe'] == true,
  );
}

/// GET /v1/me/referrals: a friend who joined with my invite (newest first).
class Referral {
  const Referral({required this.player, required this.joinedAt, required this.points});
  final PlayerSummary player;
  final DateTime joinedAt;
  final int points;

  factory Referral.fromJson(Map<String, dynamic> j) => Referral(
    player: PlayerSummary.fromJson((j['player'] as Map).cast()),
    joinedAt: _date(j['joinedAt']),
    points: (j['points'] as num?)?.toInt() ?? 0,
  );
}

class LeaderboardRow {
  const LeaderboardRow({required this.rank, required this.player, this.frame, this.mainGame, required this.wins, required this.votes, required this.battles});
  final int rank;

  /// The game the player battled in most during the period (shown under the name).
  final String? mainGame;
  final PlayerSummary player;
  final Map<String, dynamic>? frame;
  final int wins;
  final int votes;
  final int battles;

  factory LeaderboardRow.fromJson(Map<String, dynamic> j) {
    final p = (j['player'] as Map).cast<String, dynamic>();
    return LeaderboardRow(
      rank: (j['rank'] as num).toInt(),
      player: PlayerSummary.fromJson(p),
      frame: (p['activeFrame'] as Map?)?.cast<String, dynamic>(),
      mainGame: (j['mainGame'] as Map?)?['name'] as String?,
      wins: (j['wins'] as num?)?.toInt() ?? 0,
      votes: (j['votes'] as num?)?.toInt() ?? 0,
      battles: (j['battles'] as num?)?.toInt() ?? 0,
    );
  }
}

class Leaderboard {
  const Leaderboard({required this.items, this.me});
  final List<LeaderboardRow> items;
  final LeaderboardRow? me;
}

class BlockedPlayer {
  const BlockedPlayer({required this.player, required this.blockedAt});
  final PlayerSummary player;
  final DateTime blockedAt;
}
