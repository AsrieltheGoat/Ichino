import 'account_snapshot.dart';
import 'app_config.dart';

/// Result of preparing a zero-score deletion.
class ScoreDeletion {
  const ScoreDeletion({
    required this.detail,
    required this.previousAchievement,
  });

  final Map<String, dynamic> detail;
  final int previousAchievement;
}

class MutationEngine {
  MutationEngine._();

  static int _asInt(Object? value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static String validateInt32(int value) {
    if (value < IchinoDefaults.int32Min || value > IchinoDefaults.int32Max) {
      return 'Value must be between ${IchinoDefaults.int32Min} and ${IchinoDefaults.int32Max}';
    }
    return '';
  }

  static String validateQuantity(int quantity) {
    if (quantity < 1) return 'Quantity must be at least 1';
    if (quantity > 1000000000) return 'Maximum quantity per request: 1,000,000,000';
    return '';
  }

  static Map<String, dynamic> ensureUserData(Map<String, dynamic> userAll) {
    var list = userAll['userData'];
    if (list is! List || list.isEmpty || list.first is! Map) {
      final data = <String, dynamic>{};
      userAll['userData'] = <dynamic>[data];
      return data;
    }
    final data = (list.first as Map).cast<String, dynamic>();
    list.first = data;
    return data;
  }

  static Map<String, dynamic> ensurePreviewRating(
    Map<String, dynamic> userAll,
  ) {
    var list = userAll['userRatingList'];
    if (list is! List || list.isEmpty || list.first is! Map) {
      final rating = <String, dynamic>{
        'rating': 0,
        'ratingList': <dynamic>[],
        'newRatingList': <dynamic>[],
        'nextRatingList': <dynamic>[],
        'nextNewRatingList': <dynamic>[],
        'udemae': <String, dynamic>{},
      };
      userAll['userRatingList'] = <dynamic>[rating];
      return rating;
    }
    final rating = (list.first as Map).cast<String, dynamic>();
    list.first = rating;
    return rating;
  }

  static List<Map<String, dynamic>> ensureItemList(
    Map<String, dynamic> userAll,
  ) {
    final existing = userAll['userItemList'];
    final normalized = <Map<String, dynamic>>[];
    if (existing is List) {
      for (final entry in existing) {
        if (entry is Map) normalized.add(Map<String, dynamic>.from(entry));
      }
    }
    userAll['userItemList'] = normalized;
    return normalized;
  }

  static String addItemQuantity(
    Map<String, dynamic> userAll, {
    required int kind,
    required int itemId,
    required int quantity,
  }) {
    final error = validateQuantity(quantity);
    if (error.isNotEmpty) return error;
    if (itemId <= 0) return 'ID must be a positive integer';
    final items = ensureItemList(userAll);
    for (final item in items) {
      if (_asInt(item['itemKind']) == kind &&
          _asInt(item['itemId']) == itemId) {
        final current = _asInt(item['stock']);
        if (current > IchinoDefaults.int32Max - quantity) {
          return 'The new inventory total exceeds the 32-bit integer limit';
        }
        item['stock'] = current + quantity;
        item['isValid'] = true;
        return '';
      }
    }
    items.add(<String, dynamic>{
      'itemKind': kind,
      'itemId': itemId,
      'stock': quantity,
      'isValid': true,
    });
    return '';
  }

  static String addPartner(Map<String, dynamic> userAll, int partnerId) {
    return addItemQuantity(userAll, kind: 10, itemId: partnerId, quantity: 1);
  }

  static String addCollection(
    Map<String, dynamic> userAll, {
    required int kind,
    required int itemId,
    required int quantity,
  }) {
    if (!kCollectionKinds.contains(kind)) return 'Unsupported collectible category';
    return addItemQuantity(
      userAll,
      kind: kind,
      itemId: itemId,
      quantity: quantity,
    );
  }

  static int destroyStandardTickets(Map<String, dynamic> userAll) {
    var cleared = 0;
    final clearedIds = <int>{};
    for (final item in ensureItemList(userAll)) {
      final kind = _asInt(item['itemKind']);
      final id = _asInt(item['itemId']);
      final stock = _asInt(item['stock']);
      if (kind == 12 && kStandardTicketIds.contains(id) && stock > 0) {
        item['stock'] = 0;
        item['isValid'] = true;
        if (clearedIds.add(id)) cleared++;
      }
    }
    final charges = userAll['userChargeList'];
    if (charges is List) {
      for (final entry in charges) {
        if (entry is! Map) continue;
        final charge = entry.cast<String, dynamic>();
        final id = _asInt(charge['chargeId']);
        final stock = _asInt(charge['stock']);
        if (kStandardTicketIds.contains(id) && stock > 0) {
          charge['stock'] = 0;
          if (clearedIds.add(id)) cleared++;
        }
      }
    }
    return cleared;
  }

  static bool hasStandardTickets(Map<String, dynamic> userAll) {
    for (final item in ensureItemList(userAll)) {
      final kind = _asInt(item['itemKind']);
      final id = _asInt(item['itemId']);
      final stock = _asInt(item['stock']);
      if (kind == 12 && kStandardTicketIds.contains(id) && stock > 0) {
        return true;
      }
    }
    final charges = userAll['userChargeList'];
    if (charges is List) {
      for (final entry in charges) {
        if (entry is! Map) continue;
        final charge = entry.cast<String, dynamic>();
        final id = _asInt(charge['chargeId']);
        final stock = _asInt(charge['stock']);
        if (kStandardTicketIds.contains(id) && stock > 0) {
          return true;
        }
      }
    }
    return false;
  }

  static String setRating(
    Map<String, dynamic> userAll, {
    int? playerRating,
    int? previewRating,
  }) {
    if (playerRating == null && previewRating == null) {
      return 'Enter a player rating or preview rating';
    }
    if (playerRating != null && (playerRating < 0 || playerRating > 99999)) {
      return 'Player rating must be between 0 and 99,999';
    }
    if (previewRating != null && (previewRating < 0 || previewRating > 99999)) {
      return 'Preview rating must be between 0 and 99,999';
    }
    final userData = ensureUserData(userAll);
    if (playerRating != null) {
      userData['playerRating'] = playerRating;
      final highest = _asInt(userData['highestRating']);
      if (playerRating > highest) userData['highestRating'] = playerRating;
    }
    if (previewRating != null) {
      ensurePreviewRating(userAll)['rating'] = previewRating;
    }
    return '';
  }

  static String setMileage(Map<String, dynamic> userAll, int mileage) {
    final error = validateInt32(mileage);
    if (error.isNotEmpty) return error;
    final userData = ensureUserData(userAll);
    userData['point'] = mileage;
    userData['totalPoint'] = mileage;
    return '';
  }

  static String unlockSongs(
    Map<String, dynamic> userAll,
    Iterable<int> musicIds, {
    required bool base,
    required bool master,
    required bool remaster,
  }) {
    if (!base && !master && !remaster) return 'Select at least one unlock type';
    final ids = musicIds.toSet();
    if (ids.isEmpty) return 'Select a song first';
    for (final id in ids) {
      if (id <= 0) return 'Song ID must be a positive integer';
      if (base) {
        final error = addItemQuantity(
          userAll,
          kind: 5,
          itemId: id,
          quantity: 1,
        );
        if (error.isNotEmpty) return error;
      }
      if (master) {
        final error = addItemQuantity(
          userAll,
          kind: 6,
          itemId: id,
          quantity: 1,
        );
        if (error.isNotEmpty) return error;
      }
      if (remaster) {
        final error = addItemQuantity(
          userAll,
          kind: 7,
          itemId: id,
          quantity: 1,
        );
        if (error.isNotEmpty) return error;
      }
    }
    return '';
  }

  /// ItemKind 4 = Present. The present ID is `presentType * 1,000,000 + itemId`,
  /// where presentType 5 = ItemKind.Music (base song unlock).
  static const int presentKind = 4;
  static const int presentKindConvert = 1000000;
  static const int musicPresentType = 5;

  static int giftSongPresentId(int musicId) =>
      musicPresentType * presentKindConvert + musicId;

  /// Add songs to userItemList as gifts (ItemKind 4).
  static String sendGiftSongs(
    Map<String, dynamic> userAll,
    Iterable<int> musicIds,
  ) {
    final ids = musicIds.toSet();
    if (ids.isEmpty) return 'Select a song first';
    for (final id in ids) {
      if (id <= 0) return 'Song ID must be a positive integer';
      if (id >= presentKindConvert) return 'Song ID exceeds the gift encoding range';
      final error = addItemQuantity(
        userAll,
        kind: presentKind,
        itemId: giftSongPresentId(id),
        quantity: 1,
      );
      if (error.isNotEmpty) return error;
    }
    return '';
  }

  static ScoreDeletion? zeroScore(
    Map<String, dynamic> userAll,
    int musicId,
    int level,
  ) {
    final rawList = userAll['userMusicDetailList'];
    if (rawList is! List) return null;
    for (var index = 0; index < rawList.length; index++) {
      final entry = rawList[index];
      if (entry is! Map) continue;
      final map = entry.cast<String, dynamic>();
      if (_asInt(map['musicId']) == musicId && _asInt(map['level']) == level) {
        final previous = _asInt(map['achievement']);
        map['achievement'] = 0;
        map['deluxscoreMax'] = 0;
        map['comboStatus'] = 0;
        map['syncStatus'] = 0;
        map['scoreRank'] = 0;
        map['extNum1'] = 0;
        rawList[index] = map;
        return ScoreDeletion(detail: map, previousAchievement: previous);
      }
    }
    return null;
  }

  /// Builds a full zero-achievement UserPlaylog with both new-record flags set.
  /// This is the "newBest" part of the delete-score trick: the next score write
  /// treats this all-zero result as the new best record.
  static Map<String, dynamic> buildZeroScorePlaylog({
    required AppConfig config,
    required int loginId,
    required int loginDateTime,
    required int musicId,
    required int level,
    required String playDate,
    required String userPlayDate,
  }) {
    final playlog = <String, dynamic>{
      'userId': 0,
      'orderId': 1,
      'playlogId': loginId,
      'version': 26000,
      'placeId': config.placeId,
      'placeName': config.placeName,
      'loginDate': loginDateTime,
      'playDate': playDate,
      'userPlayDate': userPlayDate,
      'type': 0,
      'musicId': musicId,
      'level': level,
      'trackNo': 0,
      'vsMode': 0,
      'vsUserName': '',
      'vsStatus': 0,
      'vsUserRating': 0,
      'vsUserAchievement': 0,
      'vsUserGradeRank': 0,
      'vsRank': 0,
      'playerNum': 1,
      'playedUserId1': 0,
      'playedUserId2': 0,
      'playedUserId3': 0,
      'playedUserName1': '',
      'playedUserName2': '',
      'playedUserName3': '',
      'playedMusicLevel1': 0,
      'playedMusicLevel2': 0,
      'playedMusicLevel3': 0,
      'achievement': 0,
      'deluxscore': 0,
      'scoreRank': 0,
      'maxCombo': 0,
      'totalCombo': 0,
      'maxSync': 0,
      'totalSync': 0,
      'isTap': false,
      'isHold': false,
      'isSlide': false,
      'isTouch': false,
      'isBreak': false,
      'isCriticalDisp': false,
      'isFastLateDisp': true,
      'fastCount': 0,
      'lateCount': 0,
      'isAchieveNewRecord': true,
      'isDeluxscoreNewRecord': true,
      'comboStatus': 0,
      'syncStatus': 0,
      'isClear': false,
      'beforeRating': 0,
      'afterRating': 0,
      'beforeGrade': 0,
      'afterGrade': 0,
      'afterGradeRank': 0,
      'beforeDeluxRating': 0,
      'afterDeluxRating': 0,
      'isPlayTutorial': false,
      'isEventMode': false,
      'isFreedomMode': false,
      'playMode': 0,
      'isNewFree': false,
      'trialPlayAchievement': -1,
      'extNum1': 0,
      'extNum2': 0,
      'extNum4': 0,
      'extBool1': false,
      'extBool2': false,
      'extBool3': false,
    };
    for (var index = 1; index <= 5; index++) {
      playlog['characterId$index'] = 0;
      playlog['characterLevel$index'] = 0;
      playlog['characterAwakening$index'] = 0;
    }
    for (final prefix in <String>['tap', 'hold', 'slide', 'touch', 'break']) {
      for (final suffix in <String>[
        'CriticalPerfect',
        'Perfect',
        'Great',
        'Good',
        'Miss',
      ]) {
        playlog['$prefix$suffix'] = 0;
      }
    }
    return playlog;
  }
}
