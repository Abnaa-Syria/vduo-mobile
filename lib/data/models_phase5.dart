part of 'models.dart';

// ───────────── Phase 5: customization, gifts, popularity ─────────────

/// A frame, theme or avatar from /v1/cosmetics.
class Cosmetic {
  const Cosmetic({
    required this.id,
    required this.kind,
    required this.slug,
    required this.name,
    required this.isFree,
    required this.isDefault,
    this.priceSar,
    this.assetUrl,
    this.metadata,
    this.productId,
    this.palette = const [],
    this.corners,
    required this.owned,
    required this.active,
    required this.purchasable,
  });

  final String id;
  final String kind; // FRAME | THEME | AVATAR
  final String slug;
  final String name;
  final bool isFree;
  final bool isDefault;
  final String? priceSar;
  final String? assetUrl;
  final Map<String, dynamic>? metadata;
  final String? productId;

  /// THEME only: bg, surface, surface-raised, accent, accent-secondary, text-primary.
  final List<String?> palette;
  final String? corners;
  final bool owned;
  final bool active;
  final bool purchasable;

  bool get premium => !isFree;

  /// The frame as the avatar widget draws it (FRAME only).
  Map<String, dynamic> get frameJson => {'assetUrl': assetUrl, 'metadata': metadata};

  /// THEME only: the full token map.
  Map<String, dynamic> get themeTokens => ((metadata?['tokens'] as Map?) ?? const {}).cast<String, dynamic>();
  String get appearance => (metadata?['appearance'] as String?) ?? 'dark';

  factory Cosmetic.fromJson(Map<String, dynamic> j) => Cosmetic(
        id: j['id'] as String,
        kind: j['kind'] as String,
        slug: j['slug'] as String,
        name: j['name'] as String,
        isFree: j['isFree'] == true,
        isDefault: j['isDefault'] == true,
        priceSar: j['priceSar']?.toString(),
        assetUrl: j['assetUrl'] as String?,
        metadata: (j['metadata'] as Map?)?.cast<String, dynamic>(),
        productId: j['storeProductId'] as String?,
        palette: [for (final p in (j['palette'] as List? ?? const [])) p as String?],
        corners: j['corners'] as String?,
        owned: j['owned'] == true,
        active: j['active'] == true,
        purchasable: j['purchasable'] == true,
      );
}

class GiftItem {
  const GiftItem({
    required this.id,
    required this.slug,
    required this.name,
    required this.kind,
    required this.tier,
    this.priceSar,
    this.popularityValue,
    this.iconUrl,
    this.productId,
    required this.available,
  });

  final String id;
  final String slug;
  final String name;
  final String kind; // GIFT | STICKER
  final String tier; // ENTRY | STANDARD | MID | ADVANCED | LEGENDARY
  final String? priceSar;
  final int? popularityValue;
  final String? iconUrl;
  final String? productId;
  final bool available;

  bool get sticker => kind == 'STICKER';

  factory GiftItem.fromJson(Map<String, dynamic> j, {String? tier}) => GiftItem(
        id: j['id'] as String,
        slug: j['slug'] as String,
        name: j['name'] as String,
        kind: j['kind'] as String,
        tier: (j['tier'] as String?) ?? tier ?? 'ENTRY',
        priceSar: j['priceSar']?.toString(),
        popularityValue: (j['popularityValue'] as num?)?.toInt(),
        iconUrl: j['iconUrl'] as String?,
        productId: j['storeProductId'] as String?,
        available: j['available'] != false,
      );
}

class GiftTier {
  const GiftTier({required this.tier, required this.items});
  final String tier;
  final List<GiftItem> items;

  String get label => tier[0] + tier.substring(1).toLowerCase();
}

class CollectedGift {
  const CollectedGift({required this.gift, required this.count});
  final GiftItem gift;
  final int count;
}

class Popularity {
  const Popularity({required this.popularity, required this.sources, required this.collected, required this.collection});
  final int popularity;
  final Map<String, int> sources;
  final int collected;
  final List<CollectedGift> collection;

  factory Popularity.fromJson(Map<String, dynamic> j) => Popularity(
        popularity: (j['popularity'] as num).toInt(),
        sources: {for (final e in ((j['sources'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()},
        collected: (j['collected'] as num?)?.toInt() ?? 0,
        collection: [
          for (final c in (j['collection'] as List? ?? const []))
            CollectedGift(gift: GiftItem.fromJson((c as Map).cast()), count: (c['count'] as num).toInt()),
        ],
      );
}
