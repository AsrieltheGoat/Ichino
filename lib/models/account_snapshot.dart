import 'dart:convert';

import '../utils/format.dart';

/// Non-collection (paid) tickets are represented by itemKind 12 and ids 2/3/5.
const Set<int> kStandardTicketIds = <int>{2, 3, 5};

const Set<int> kCollectionKinds = <int>{1, 2, 3, 11};
const Set<int> kCollectionItemIds = <int>{1, 2, 3, 4, 11, 12};

/// Snapshot of the account data needed to build an UpsertUserAll payload.
/// We keep the raw JSON because different private servers add optional fields
/// that should survive a round trip.
class AccountSnapshot {
  AccountSnapshot({
    required this.userAll,
    required this.warnings,
    required this.refreshedAt,
    this.banState,
  });

  final Map<String, dynamic> userAll;
  final List<String> warnings;
  final DateTime refreshedAt;
  final int? banState;

  static List<Map<String, dynamic>> listOf(
    Map<String, dynamic> source,
    String key,
  ) {
    final value = source[key];
    if (value is! List) return <Map<String, dynamic>>[];
    return value
        .whereType<Map>()
        .map((entry) => entry.cast<String, dynamic>())
        .toList();
  }

  static Map<String, dynamic> firstMap(
    Map<String, dynamic> source,
    String key,
  ) {
    final list = listOf(source, key);
    if (list.isNotEmpty) return list.first;
    final value = source[key];
    if (value is Map) return value.cast<String, dynamic>();
    return <String, dynamic>{};
  }

  Map<String, dynamic> get userData => firstMap(userAll, 'userData');
  Map<String, dynamic> get userExtend => firstMap(userAll, 'userExtend');
  Map<String, dynamic> get userOption => firstMap(userAll, 'userOption');
  Map<String, dynamic> get userRating => firstMap(userAll, 'userRatingList');

  List<Map<String, dynamic>> get itemList => listOf(userAll, 'userItemList');
  List<Map<String, dynamic>> get musicList =>
      listOf(userAll, 'userMusicDetailList');
  List<Map<String, dynamic>> get characterList =>
      listOf(userAll, 'userCharacterList');
  List<Map<String, dynamic>> get ratingList =>
      listOf(userAll, 'userRatingList');
  List<Map<String, dynamic>> get mapList => listOf(userAll, 'userMapList');
  List<Map<String, dynamic>> get favoriteList =>
      listOf(userAll, 'userFavoriteList');
  List<Map<String, dynamic>> get intimateList =>
      listOf(userAll, 'userIntimateList');

  List<Map<String, dynamic>> itemsOfKind(int kind) => itemList
      .where((item) => (item['itemKind'] as num?)?.toInt() == kind)
      .toList();

  Iterable<int> ownedItemIds(int kind) sync* {
    for (final item in itemsOfKind(kind)) {
      final id = item['itemId'];
      final stock = item['stock'];
      if (id is num && stock is num && stock.toInt() > 0) {
        yield id.toInt();
      }
    }
  }

  bool ownsItem(int kind, int itemId) => ownedItemIds(kind).contains(itemId);

  List<Map<String, dynamic>> get ticketItems => itemsOfKind(12);

  /// The client stores paid tickets in userCharge instead of userItemList (itemKind 12).
  List<Map<String, dynamic>> get chargeList =>
      listOf(userAll, 'userChargeList');

  /// Support both userCharge and matching itemKind 12 entries in older snapshots.
  List<Map<String, dynamic>> get blockingTickets {
    final result = <Map<String, dynamic>>[];
    final seen = <int>{};
    for (final item in ticketItems) {
      final id = (item['itemId'] as num?)?.toInt() ?? 0;
      final stock = (item['stock'] as num?)?.toInt() ?? 0;
      if (kStandardTicketIds.contains(id) && stock > 0 && seen.add(id)) {
        result.add(item);
      }
    }
    for (final charge in chargeList) {
      final id = (charge['chargeId'] as num?)?.toInt() ?? 0;
      final stock = (charge['stock'] as num?)?.toInt() ?? 0;
      if (kStandardTicketIds.contains(id) && stock > 0 && seen.add(id)) {
        result.add(<String, dynamic>{...charge, 'itemId': id, 'itemKind': 12});
      }
    }
    return result;
  }

  bool get hasBlockingTickets => blockingTickets.isNotEmpty;

  String get userName {
    final name = toHalfWidth((userData['userName'] ?? '').toString());
    return name.isEmpty ? 'Unnamed player' : name;
  }

  int get userIconId => (userData['iconId'] as num?)?.toInt() ?? 0;

  int get playerRating =>
      (userData['playerRating'] as num?)?.toInt() ??
      (userRating['rating'] as num?)?.toInt() ??
      0;

  int get previewRating =>
      (userRating['rating'] as num?)?.toInt() ?? playerRating;

  int get point => (userData['point'] as num?)?.toInt() ?? 0;

  int get totalPoint => (userData['totalPoint'] as num?)?.toInt() ?? 0;

  int get playCount => (userData['playCount'] as num?)?.toInt() ?? 0;

  int get musicCount => musicList.length;

  int get uniqueSongCount =>
      musicList.map((m) => (m['musicId'] as num?)?.toInt() ?? 0).toSet().length;

  int get partnerCount => itemsOfKind(10).length;

  int get collectionCount => itemList
      .where(
        (item) =>
            (item['itemKind'] as num?)?.toInt() == 1 ||
            (item['itemKind'] as num?)?.toInt() == 2 ||
            (item['itemKind'] as num?)?.toInt() == 3 ||
            (item['itemKind'] as num?)?.toInt() == 11,
      )
      .length;

  AccountSnapshot copyWith({
    Map<String, dynamic>? userAll,
    List<String>? warnings,
    DateTime? refreshedAt,
    int? banState,
  }) {
    return AccountSnapshot(
      userAll: userAll ?? this.userAll,
      warnings: warnings ?? this.warnings,
      refreshedAt: refreshedAt ?? this.refreshedAt,
      banState: banState ?? this.banState,
    );
  }

  /// Deep clone used before applying a mutation so failed requests leave the
  /// current snapshot untouched.
  Map<String, dynamic> deepCloneUserAll() =>
      jsonDecode(jsonEncode(userAll)) as Map<String, dynamic>;
}
