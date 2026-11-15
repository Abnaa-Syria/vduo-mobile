/// Plain models for the player API responses.
library;

part 'models_phase3.dart';
part 'models_phase4.dart';
part 'models_phase5.dart';

DateTime _date(Object? v) => DateTime.parse(v as String).toLocal();

class Game {
  const Game({required this.id, required this.name, this.slug});
  final String id;
  final String name;
  final String? slug;

  factory Game.fromJson(Map<String, dynamic> j) => Game(id: j['id'] as String, name: j['name'] as String, slug: j['slug'] as String?);
}

class PlayerSummary {
  const PlayerSummary({required this.id, required this.username, this.avatarUrl});
  final String id;
  final String username;
  final String? avatarUrl;

  factory PlayerSummary.fromJson(Map<String, dynamic> j) =>
      PlayerSummary(id: j['id'] as String, username: j['username'] as String, avatarUrl: j['avatarUrl'] as String?);
}

class BattleClip {
  const BattleClip({required this.side, this.clipId, this.videoUrl, this.thumbnailUrl, this.durationSec, required this.isMine, this.title, this.player});
  final String side; // 'A' | 'B'

  /// Only after voting has closed.
  final String? clipId;
  final String? videoUrl;
  final String? thumbnailUrl;
  final int? durationSec;
  final bool isMine;

  /// Only after voting has closed.
  final String? title;
  final PlayerSummary? player;

  factory BattleClip.fromJson(Map<String, dynamic> j) => BattleClip(
        side: j['side'] as String,
        clipId: j['clipId'] as String?,
        videoUrl: j['videoUrl'] as String?,
        thumbnailUrl: j['thumbnailUrl'] as String?,
        durationSec: (j['durationSec'] as num?)?.toInt(),
        isMine: j['isMine'] == true,
        title: j['title'] as String?,
        player: j['player'] is Map ? PlayerSummary.fromJson((j['player'] as Map).cast()) : null,
      );
}

class BattleResults {
  const BattleResults({this.winnerSide, required this.votesA, required this.votesB, required this.percentA, required this.percentB, required this.totalVotes});
  final String? winnerSide; // null = draw
  final int votesA;
  final int votesB;
  final int percentA;
  final int percentB;
  final int totalVotes;

  factory BattleResults.fromJson(Map<String, dynamic> j) => BattleResults(
        winnerSide: j['winnerSide'] as String?,
        votesA: (j['votesA'] as num).toInt(),
        votesB: (j['votesB'] as num).toInt(),
        percentA: (j['percentA'] as num).toInt(),
        percentB: (j['percentB'] as num).toInt(),
        totalVotes: (j['totalVotes'] as num).toInt(),
      );
}

class Battle {
  const Battle({
    required this.id,
    required this.status,
    required this.game,
    required this.votingEndsAt,
    required this.isParticipant,
    this.mySide,
    this.myVote,
    required this.canVote,
    required this.clips,
    this.results,
    this.rematch,
  });

  /// Participants only: whether a rematch can be (or was) requested.
  final RematchState? rematch;
  final String id;
  final String status; // ACTIVE | CLOSED | CANCELLED
  final Game game;
  final DateTime votingEndsAt;
  final bool isParticipant;
  final String? mySide;
  final String? myVote;
  final bool canVote;
  final List<BattleClip> clips;
  final BattleResults? results;

  BattleClip get clipA => clips.firstWhere((c) => c.side == 'A');
  BattleClip get clipB => clips.firstWhere((c) => c.side == 'B');
  bool get isClosed => status == 'CLOSED';
  bool get isCancelled => status == 'CANCELLED';
  bool get votingOpen => status == 'ACTIVE' && votingEndsAt.isAfter(DateTime.now());

  factory Battle.fromJson(Map<String, dynamic> j) => Battle(
        id: j['id'] as String,
        status: j['status'] as String,
        game: Game.fromJson((j['game'] as Map).cast()),
        votingEndsAt: _date(j['votingEndsAt']),
        isParticipant: j['isParticipant'] == true,
        mySide: j['mySide'] as String?,
        myVote: j['myVote'] as String?,
        canVote: j['canVote'] == true,
        clips: [for (final c in j['clips'] as List) BattleClip.fromJson((c as Map).cast())],
        results: j['results'] is Map ? BattleResults.fromJson((j['results'] as Map).cast()) : null,
        rematch: j['rematch'] is Map ? RematchState.fromJson((j['rematch'] as Map).cast()) : null,
      );
}

class FeedClip {
  const FeedClip({
    required this.id,
    required this.title,
    this.videoUrl,
    this.thumbnailUrl,
    this.durationSec,
    required this.likesCount,
    required this.commentsCount,
    required this.createdAt,
    required this.game,
    required this.owner,
    required this.likedByMe,
    this.waitingForOpponent = false,
    this.liveBattleId,
    this.description,
    this.battleId,
    this.battleResult,
  });

  final String? description;

  /// The clip's last finished battle (null if none): its id and WON | LOST | TIE.
  final String? battleId;
  final String? battleResult;

  /// Only meaningful in the player's own gallery: the clip is waiting or in a live battle.
  final bool waitingForOpponent;
  final String? liveBattleId;
  bool get isLive => waitingForOpponent || liveBattleId != null;

  final String id;
  final String title;
  final String? videoUrl;
  final String? thumbnailUrl;
  final int? durationSec;
  final int likesCount;
  final int commentsCount;
  final DateTime createdAt;
  final Game game;
  final PlayerSummary owner;
  final bool likedByMe;

  FeedClip copyWith({int? likesCount, bool? likedByMe, int? commentsCount, String? title, String? description}) => FeedClip(
        id: id,
        title: title ?? this.title,
        description: description ?? this.description,
        videoUrl: videoUrl,
        thumbnailUrl: thumbnailUrl,
        durationSec: durationSec,
        likesCount: likesCount ?? this.likesCount,
        commentsCount: commentsCount ?? this.commentsCount,
        createdAt: createdAt,
        waitingForOpponent: waitingForOpponent,
        liveBattleId: liveBattleId,
        battleId: battleId,
        battleResult: battleResult,
        game: game,
        owner: owner,
        likedByMe: likedByMe ?? this.likedByMe,
      );

  factory FeedClip.fromJson(Map<String, dynamic> j) => FeedClip(
        id: j['id'] as String,
        title: j['title'] as String,
        description: j['description'] as String?,
        videoUrl: j['videoUrl'] as String?,
        thumbnailUrl: j['thumbnailUrl'] as String?,
        durationSec: (j['durationSec'] as num?)?.toInt(),
        likesCount: (j['likesCount'] as num?)?.toInt() ?? 0,
        commentsCount: (j['commentsCount'] as num?)?.toInt() ?? 0,
        createdAt: _date(j['createdAt']),
        game: Game.fromJson((j['game'] as Map).cast()),
        owner: PlayerSummary.fromJson((j['owner'] as Map).cast()),
        likedByMe: j['likedByMe'] == true,
        waitingForOpponent: (j['live'] as Map?)?['waitingForOpponent'] == true,
        liveBattleId: (j['live'] as Map?)?['battleId'] as String?,
        battleId: (j['battle'] as Map?)?['id'] as String?,
        battleResult: (j['battle'] as Map?)?['result'] as String?,
      );
}

class CreditWallet {
  const CreditWallet({required this.free, required this.purchased, required this.dailyAllowance});
  final int free;
  final int purchased;
  final int dailyAllowance;
  int get total => free + purchased;

  factory CreditWallet.fromJson(Map<String, dynamic> j) => CreditWallet(
        free: (j['free'] as num).toInt(),
        purchased: (j['purchased'] as num).toInt(),
        dailyAllowance: (j['dailyAllowance'] as num).toInt(),
      );
}

class Wallet {
  const Wallet({required this.voting, required this.challenge});
  final CreditWallet voting;
  final CreditWallet challenge;

  factory Wallet.fromJson(Map<String, dynamic> j) =>
      Wallet(voting: CreditWallet.fromJson((j['voting'] as Map).cast()), challenge: CreditWallet.fromJson((j['challenge'] as Map).cast()));
}
