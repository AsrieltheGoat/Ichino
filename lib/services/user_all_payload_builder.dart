import 'dart:convert';
import 'dart:math';

import '../models/app_config.dart';

/// Build the `UpsertUserAllApi` request.
///
/// Based on `UserAllPayloadBuilder` in Ichino-master:
///   * Filter `userData`, `userOption` and `userRating` according to client upload rules.
///     Sending all raw GetUser*Api fields may cause the server to silently discard the request.
///   * Lists such as `userItemList` need an `isNew*List` string with one flag per row:
///     `'1'` for a missing primary key (insert), `'0'` for an existing one (update).
class UserAllPayloadBuilder {
  const UserAllPayloadBuilder(this.config);

  final AppConfig config;

  /// Placeholder song from the reference implementation (eaquira settings default).
  static const int placeholderMusicId = 11538;

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static Map<String, dynamic> _cloneMap(Map<String, dynamic> value) =>
      (jsonDecode(jsonEncode(value)) as Map).cast<String, dynamic>();

  static Map<String, dynamic> _firstMap(
    Map<String, dynamic> source,
    String key,
  ) {
    final value = source[key];
    if (value is List && value.isNotEmpty && value.first is Map) {
      return Map<String, dynamic>.from(
        (value.first as Map).cast<String, dynamic>(),
      );
    }
    if (value is Map) {
      return Map<String, dynamic>.from(value.cast<String, dynamic>());
    }
    return <String, dynamic>{};
  }

  static List<Map<String, dynamic>> _mapList(Object? value) {
    if (value is! List) return <Map<String, dynamic>>[];
    return value
        .whereType<Map>()
        .map(
          (entry) => Map<String, dynamic>.from(entry.cast<String, dynamic>()),
        )
        .toList();
  }

  static Map<String, dynamic> _map(Object? value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value.cast<String, dynamic>());
    }
    return <String, dynamic>{};
  }

  static const Duration _shanghaiOffset = Duration(hours: 8);

  static DateTime _shanghaiNow() => DateTime.now().toUtc().add(_shanghaiOffset);

  static DateTime _shanghaiFromUnixSeconds(int seconds) =>
      DateTime.fromMillisecondsSinceEpoch(
        seconds * 1000,
        isUtc: true,
      ).add(_shanghaiOffset);

  static String _two(int value) => value.toString().padLeft(2, '0');

  static String _formatDate(DateTime dt) =>
      '${dt.year}-${_two(dt.month)}-${_two(dt.day)}';

  static String _formatDateTime(DateTime dt) =>
      '${_formatDate(dt)} ${_two(dt.hour)}:${_two(dt.minute)}:${_two(dt.second)}';

  static String _formatPlayDateTime(DateTime dt) => '${_formatDateTime(dt)}.0';

  /// "1.60.00" -> 1060000.
  static int _convertVersionNumber(String version) {
    final parts = version.split('.');
    if (parts.length != 3) return 1053000;
    final major = int.tryParse(parts[0]);
    final minor = int.tryParse(parts[1]);
    final patch = int.tryParse(parts[2]);
    if (major == null || minor == null || patch == null) return 1053000;
    return major * 1000000 + minor * 1000 + patch;
  }

  /// Placeholder `musicData` from the reference implementation.
  static Map<String, dynamic> placeholderMusicData({int? musicId}) =>
      <String, dynamic>{
        'musicId': musicId ?? placeholderMusicId,
        'level': 0,
        'playCount': 1,
        'achievement': 0,
        'comboStatus': 0,
        'syncStatus': 0,
        'deluxscoreMax': 0,
        'scoreRank': 0,
        'extNum1': 0,
      };

  static int calcRandom({Random? random}) {
    final rng = random ?? Random();
    const max = 1037933;
    final num2 = (rng.nextInt(max - 1) + 1) * 2069 + 1024;
    var num3 = 0;
    var n = num2;
    for (var i = 0; i < 32; i++) {
      num3 <<= 1;
      num3 += n % 2;
      n >>= 1;
    }
    return num3.toSigned(32);
  }

  Map<String, dynamic> build({
    required int userId,
    required int loginId,
    required int loginDateTime,
    required Map<String, dynamic> userAll,
    List<Map<String, dynamic>> playlogList = const <Map<String, dynamic>>[],
  }) {
    final rawUserData = _firstMap(userAll, 'userData');
    final playerRating = _asInt(rawUserData['playerRating']);
    final charaSlot =
        (rawUserData['charaSlot'] is List
                ? rawUserData['charaSlot'] as List
                : const <dynamic>[])
            .map(_asInt)
            .toList();
    final paddedCharaSlot = List<int>.generate(
      5,
      (i) => i < charaSlot.length ? charaSlot[i] : 0,
    );

    final now = _shanghaiNow();
    final playDate = _formatDate(now);
    final playDateTime = _formatPlayDateTime(now);
    final loginDate = _formatPlayDateTime(
      _shanghaiFromUnixSeconds(loginDateTime),
    );

    // Exclude certain GetUserDataApi fields from UpsertUserAll userData,
    // or the server will silently discard the entire request.
    final newUserData = _cloneMap(rawUserData)
      ..remove('friendCode')
      ..remove('nameplateId')
      ..remove('trophyId')
      ..remove('cmLastEmoneyBrand')
      ..remove('cmLastEmoneyCredit');
    newUserData
      ..['accessCode'] = ''
      ..['isNetMember'] = 1
      ..['playCount'] = _asInt(rawUserData['playCount']) + 1
      ..['currentPlayCount'] = _asInt(rawUserData['currentPlayCount']) + 1
      ..['lastGameId'] = 'SDGB'
      ..['lastLoginDate'] = loginDate
      ..['lastPlayDate'] = playDateTime
      ..['lastPlayCredit'] = 1
      ..['lastPlayMode'] = 0
      ..['lastPlaceId'] = config.placeId
      ..['lastPlaceName'] = config.placeName
      ..['lastAllNetId'] = 0
      ..['lastRegionId'] = config.regionId
      ..['lastRegionName'] = config.regionName
      ..['lastClientId'] = config.clientId.trim()
      ..['lastCountryCode'] = 'CHN'
      ..['banState'] = rawUserData['banState']
      ..['dateTime'] = loginDateTime;

    final userOption = _cloneMap(_firstMap(userAll, 'userOption'))
      ..remove('tempoVolume');

    final userRating = _cloneMap(_firstMap(userAll, 'userRatingList'));
    final udemae = userRating['udemae'];
    if (udemae is Map) {
      final cleanedUdemae = Map<String, dynamic>.from(
        udemae.cast<String, dynamic>(),
      );
      for (final key in <String>[
        'MaxLoseNum',
        'NpcLoseNum',
        'NpcMaxLoseNum',
        'NpcMaxWinNum',
        'NpcTotalLoseNum',
        'NpcTotalWinNum',
        'NpcWinNum',
      ]) {
        cleanedUdemae.remove(key);
      }
      userRating['udemae'] = cleanedUdemae;
    }

    final userExtend = _mapList(userAll['userExtend']);
    final playlogs = playlogList.isNotEmpty
        ? playlogList.map(_cloneMap).toList()
        : <Map<String, dynamic>>[
            _buildPlaceholderPlaylog(
              loginId: loginId,
              loginDateTime: loginDateTime,
              playerRating: playerRating,
              playDate: playDate,
              playDateTime: playDateTime,
              rawUserData: rawUserData,
              paddedCharaSlot: paddedCharaSlot,
            ),
          ];

    final upsertUserAll = <String, dynamic>{
      'userData': <dynamic>[newUserData],
      'userExtend': userExtend.isEmpty
          ? <dynamic>[<String, dynamic>{}]
          : userExtend,
      'userOption': <dynamic>[userOption],
      'userCharacterList': <dynamic>[],
      'userGhost': <dynamic>[],
      'userMapList': <dynamic>[],
      'userLoginBonusList': <dynamic>[],
      'userRatingList': <dynamic>[userRating],
      'userItemList': <dynamic>[],
      'userMusicDetailList': <dynamic>[placeholderMusicData()],
      'userCourseList': <dynamic>[],
      'userFriendSeasonRankingList': <dynamic>[],
      'userFavoriteList': <dynamic>[],
      'userActivityList': <dynamic>[],
      'userMissionDataList': <dynamic>[],
      'userGamePlaylogList': <dynamic>[
        <String, dynamic>{
          'playlogId': loginId,
          'version': rawUserData['lastRomVersion'] ?? '1.60.00',
          'playDate': playDateTime,
          'playMode': 0,
          'useTicketId': -1,
          'playCredit': 1,
          'playTrack': 1,
          'clientId': config.clientId.trim(),
          'isPlayTutorial': false,
          'isEventMode': false,
          'isNewFree': false,
          'playCount': 0,
          'playSpecial': calcRandom(),
          'playOtherUserId': 0,
        },
      ],
      'user2pPlaylog': <String, dynamic>{
        'userId1': 0,
        'userId2': 0,
        'userName1': '',
        'userName2': '',
        'regionId': 0,
        'placeId': 0,
        'user2pPlaylogDetailList': <dynamic>[],
      },
      'userIntimateList': <dynamic>[],
      'userShopItemStockList': <dynamic>[],
      'userGetPointList': <dynamic>[],
      'userTradeItemList': <dynamic>[],
      'userFavoritemusicList': <dynamic>[],
      'userKaleidxScopeList': <dynamic>[],
      'isNewCharacterList': '',
      'isNewMapList': '',
      'isNewLoginBonusList': '',
      'isNewItemList': '',
      'isNewMusicDetailList': '0',
      'isNewCourseList': '',
      'isNewFavoriteList': '',
      'isNewFriendSeasonRankingList': '',
      'isNewUserIntimateList': '',
      'isNewFavoritemusicList': '',
      'isNewKaleidxScopeList': '',
    };

    // These lists lack per-row isNew flags, so the server replaces entire tables.
    // Include them only after a successful read to avoid clearing user data with empty lists.
    if (userAll.containsKey('userChargeList')) {
      upsertUserAll['userChargeList'] = _mapList(userAll['userChargeList'])
          .map(
            (c) => <String, dynamic>{
              'chargeId': c['chargeId'],
              'stock': c['stock'],
              'purchaseDate': c['purchaseDate'],
              'validDate': c['validDate'],
            },
          )
          .toList();
    }
    if (userAll.containsKey('userActivityList')) {
      upsertUserAll['userActivityList'] = _mapList(userAll['userActivityList']);
    }
    if (userAll.containsKey('userMissionDataList')) {
      upsertUserAll['userMissionDataList'] =
          _mapList(userAll['userMissionDataList']).take(6).map((m) {
            return <String, dynamic>{
              'type': m['type'],
              'difficulty': m['difficulty'],
              'targetGenreId': m['targetGenreId'],
              'targetGenreTableId': m['targetGenreTableId'],
              'conditionGenreId': m['conditionGenreId'],
              'conditionGenreTableId': m['conditionGenreTableId'],
              'clearFlag': m['clearFlag'],
            };
          }).toList();
    }
    if (userAll.containsKey('userWeeklyData')) {
      final weekly = _map(userAll['userWeeklyData']);
      upsertUserAll['userWeeklyData'] = <String, dynamic>{
        'lastLoginWeek': weekly['lastLoginWeek'],
        'beforeLoginWeek': weekly['beforeLoginWeek'],
        'friendBonusFlag': weekly['friendBonusFlag'],
      };
    }

    return <String, dynamic>{
      'userId': userId,
      'playlogId': loginId,
      'isEventMode': false,
      'isFreePlay': false,
      'loginDateTime': loginDateTime,
      'userPlaylogList': playlogs,
      'upsertUserAll': upsertUserAll,
    };
  }

  Map<String, dynamic> _buildPlaceholderPlaylog({
    required int loginId,
    required int loginDateTime,
    required int playerRating,
    required String playDate,
    required String playDateTime,
    required Map<String, dynamic> rawUserData,
    required List<int> paddedCharaSlot,
  }) {
    final gradeRating = _asInt(rawUserData['gradeRating']);
    final playlog = <String, dynamic>{
      'userId': 0,
      'orderId': 0,
      'playlogId': loginId,
      'version': _convertVersionNumber(
        rawUserData['lastRomVersion']?.toString() ?? '',
      ),
      'placeId': config.placeId,
      'placeName': config.placeName,
      'loginDate': loginDateTime,
      'playDate': playDate,
      'userPlayDate': playDateTime,
      'type': 0,
      'musicId': placeholderMusicId,
      'level': 0,
      'trackNo': 1,
      'vsMode': 0,
      'vsUserName': '',
      'vsStatus': 0,
      'vsUserRating': 0,
      'vsUserAchievement': 0,
      'vsUserGradeRank': 0,
      'vsRank': 0,
      'playerNum': 1,
      'playedUserId1': 0,
      'playedUserName1': '',
      'playedMusicLevel1': 0,
      'playedUserId2': 0,
      'playedUserName2': '',
      'playedMusicLevel2': 0,
      'playedUserId3': 0,
      'playedUserName3': '',
      'playedMusicLevel3': 0,
      'achievement': 0,
      'deluxscore': 0,
      'scoreRank': 0,
      'maxCombo': 0,
      'totalCombo': 1,
      'maxSync': 1,
      'totalSync': 0,
      'tapCriticalPerfect': 0,
      'tapPerfect': 0,
      'tapGreat': 0,
      'tapGood': 0,
      'tapMiss': 1,
      'holdCriticalPerfect': 0,
      'holdPerfect': 0,
      'holdGreat': 0,
      'holdGood': 0,
      'holdMiss': 0,
      'slideCriticalPerfect': 0,
      'slidePerfect': 0,
      'slideGreat': 0,
      'slideGood': 0,
      'slideMiss': 0,
      'touchCriticalPerfect': 0,
      'touchPerfect': 0,
      'touchGreat': 0,
      'touchGood': 0,
      'touchMiss': 0,
      'breakCriticalPerfect': 0,
      'breakPerfect': 0,
      'breakGreat': 0,
      'breakGood': 0,
      'breakMiss': 0,
      'isTap': true,
      'isHold': false,
      'isSlide': false,
      'isTouch': false,
      'isBreak': false,
      'isCriticalDisp': false,
      'isFastLateDisp': true,
      'fastCount': 0,
      'lateCount': 0,
      'isAchieveNewRecord': false,
      'isDeluxscoreNewRecord': false,
      'comboStatus': 0,
      'syncStatus': 0,
      'isClear': false,
      'beforeRating': playerRating,
      'afterRating': playerRating,
      'beforeGrade': gradeRating,
      'afterGrade': gradeRating,
      'afterGradeRank': _asInt(rawUserData['gradeRank']),
      'beforeDeluxRating': playerRating,
      'afterDeluxRating': playerRating,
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
    for (var i = 0; i < 5; i++) {
      playlog['characterId${i + 1}'] = paddedCharaSlot[i];
      playlog['characterLevel${i + 1}'] = 1;
      playlog['characterAwakening${i + 1}'] = 0;
    }
    return playlog;
  }

  /// Replace `userItemList` and write one `isNewItemList` flag per row.
  void applyItemListPatch(
    Map<String, dynamic> packet, {
    required List<Map<String, dynamic>> items,
    String? newFlags,
  }) {
    final upsert = packet['upsertUserAll'] as Map<String, dynamic>;
    upsert['userItemList'] = items
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    upsert['isNewItemList'] =
        newFlags ?? List<String>.filled(items.length, '1').join();
  }

  /// Replace `userMusicDetailList` and write one `isNewMusicDetailList` flag per row.
  void applyMusicDetailPatch(
    Map<String, dynamic> packet, {
    required List<Map<String, dynamic>> musicDetails,
    String? newFlags,
  }) {
    final upsert = packet['upsertUserAll'] as Map<String, dynamic>;
    upsert['userMusicDetailList'] = musicDetails
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    upsert['isNewMusicDetailList'] =
        newFlags ?? List<String>.filled(musicDetails.length, '1').join();
  }

  /// Compare items with the server snapshot and return only rows to upload:
  /// `'1'` for new rows and `'0'` for changed rows.
  static ({List<Map<String, dynamic>> items, String flags}) diffItemList({
    required List<Map<String, dynamic>> baseline,
    required List<Map<String, dynamic>> current,
  }) {
    final baselineByKey = <String, String>{};
    for (final item in baseline) {
      final key = '${_asInt(item['itemKind'])}:${_asInt(item['itemId'])}';
      baselineByKey[key] = jsonEncode(item);
    }
    final items = <Map<String, dynamic>>[];
    final flags = StringBuffer();
    final seen = <String>{};
    for (final item in current) {
      final key = '${_asInt(item['itemKind'])}:${_asInt(item['itemId'])}';
      if (!seen.add(key)) continue;
      final encoded = jsonEncode(item);
      final previous = baselineByKey[key];
      if (previous == encoded) continue;
      items.add(Map<String, dynamic>.from(item));
      flags.write(previous == null ? '1' : '0');
    }
    return (items: items, flags: flags.toString());
  }

  /// Compare scores by `(musicId, level)` and return changed rows with insert/update flags.
  static ({List<Map<String, dynamic>> items, String flags}) diffMusicDetails({
    required List<Map<String, dynamic>> baseline,
    required List<Map<String, dynamic>> current,
  }) {
    final baselineByKey = <String, String>{};
    for (final item in baseline) {
      final key = '${_asInt(item['musicId'])}:${_asInt(item['level'])}';
      baselineByKey[key] = jsonEncode(item);
    }
    final items = <Map<String, dynamic>>[];
    final flags = StringBuffer();
    final seen = <String>{};
    for (final item in current) {
      final key = '${_asInt(item['musicId'])}:${_asInt(item['level'])}';
      if (!seen.add(key)) continue;
      final encoded = jsonEncode(item);
      final previous = baselineByKey[key];
      if (previous == encoded) continue;
      items.add(Map<String, dynamic>.from(item));
      flags.write(previous == null ? '1' : '0');
    }
    return (items: items, flags: flags.toString());
  }
}
