import 'dart:convert';

import '../models/account_snapshot.dart';
import '../models/app_config.dart';
import 'game_client.dart';

class MaiRepository {
  MaiRepository(this.client);

  final GameClient client;

  static const List<int> allItemKinds = <int>[
    1,
    2,
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
    12,
    13,
    14,
    15,
  ];

  static const List<int> favoriteKinds = <int>[1, 2, 3, 10, 11];

  static List<Map<String, dynamic>> _mapList(Object? value) {
    if (value is! List) return <Map<String, dynamic>>[];
    return value
        .whereType<Map>()
        .map((entry) => entry.cast<String, dynamic>())
        .toList();
  }

  static Map<String, dynamic>? _map(Object? value) {
    if (value is Map) return value.cast<String, dynamic>();
    return null;
  }

  Future<Map<String, dynamic>?> _optional(
    String api,
    Map<String, dynamic> body,
    AppConfig config,
    List<String> warnings,
  ) async {
    try {
      return await client.postJson(api, body, config);
    } on ApiException catch (error) {
      warnings.add('$api: ${error.message}');
      return null;
    }
  }

  Map<String, dynamic> _defaultRating(int rating) {
    return <String, dynamic>{
      'rating': rating,
      'ratingList': <dynamic>[],
      'newRatingList': <dynamic>[],
      'nextRatingList': <dynamic>[],
      'nextNewRatingList': <dynamic>[],
      'udemae': <String, dynamic>{
        'rate': 0,
        'maxRate': 0,
        'classValue': 0,
        'maxClassValue': 0,
        'totalWinNum': 0,
        'totalLoseNum': 0,
        'maxWinNum': 0,
        'maxLoseNum': 0,
        'winNum': 0,
        'loseNum': 0,
        'npcTotalWinNum': 0,
        'npcTotalLoseNum': 0,
        'npcMaxWinNum': 0,
        'npcMaxLoseNum': 0,
        'npcWinNum': 0,
        'npcLoseNum': 0,
      },
    };
  }

  Future<List<Map<String, dynamic>>> fetchItemKind(
    int kind,
    AppConfig config,
  ) async {
    final collected = <Map<String, dynamic>>[];
    var nextIndex = kind * 10000000000;
    var rounds = 0;
    while (rounds < 80) {
      rounds++;
      final json = await client.postJson('GetUserItemApi', <String, dynamic>{
        'userId': config.userId,
        'nextIndex': nextIndex,
        'maxCount': 100,
      }, config);
      collected.addAll(_mapList(json['userItemList']));
      final next = GameClient.asInt(json['nextIndex']);
      if (next == 0 || next == nextIndex) break;
      nextIndex = next;
    }
    return collected;
  }

  Future<List<Map<String, dynamic>>> _fetchItems(
    AppConfig config,
    List<String> warnings,
  ) async {
    final result = <Map<String, dynamic>>[];
    for (final kind in allItemKinds) {
      try {
        result.addAll(await fetchItemKind(kind, config));
      } on ApiException catch (error) {
        warnings.add('GetUserItemApi(kind=$kind): ${error.message}');
      }
    }
    return result;
  }

  Future<List<Map<String, dynamic>>> _fetchMusic(
    AppConfig config,
    List<String> warnings,
  ) async {
    final result = <Map<String, dynamic>>[];
    var nextIndex = 0;
    var rounds = 0;
    while (rounds < 200) {
      rounds++;
      final json = await _optional(
        'GetUserMusicApi',
        <String, dynamic>{
          'userId': config.userId,
          'nextIndex': nextIndex,
          'maxCount': 50,
        },
        config,
        warnings,
      );
      if (json == null) break;
      for (final group in _mapList(json['userMusicList'])) {
        result.addAll(_mapList(group['userMusicDetailList']));
      }
      result.addAll(_mapList(json['userMusicDetailList']));
      final next = GameClient.asInt(json['nextIndex']);
      if (next == 0 || next == nextIndex) break;
      nextIndex = next;
    }
    return result;
  }

  Future<List<Map<String, dynamic>>> _fetchMaps(
    AppConfig config,
    List<String> warnings,
  ) async {
    final result = <Map<String, dynamic>>[];
    var nextIndex = 0;
    var rounds = 0;
    while (rounds < 200) {
      rounds++;
      final json = await _optional(
        'GetUserMapApi',
        <String, dynamic>{'userId': config.userId, 'nextIndex': nextIndex},
        config,
        warnings,
      );
      if (json == null) break;
      result.addAll(_mapList(json['userMapList']));
      final next = GameClient.asInt(json['nextIndex']);
      if (next == 0 || next == nextIndex) break;
      nextIndex = next;
    }
    return result;
  }

  Future<List<Map<String, dynamic>>> _fetchFavorites(
    AppConfig config,
    List<String> warnings,
  ) async {
    final result = <Map<String, dynamic>>[];
    for (final kind in favoriteKinds) {
      final json = await _optional(
        'GetUserFavoriteApi',
        <String, dynamic>{'userId': config.userId, 'itemKind': kind},
        config,
        warnings,
      );
      if (json == null) continue;
      final favorite = _map(json['userFavorite']);
      if (favorite == null) continue;
      final ids = favorite['itemIdList'];
      result.add(<String, dynamic>{
        'itemKind': GameClient.asInt(favorite['itemKind'], kind),
        'itemIdList': ids is List ? ids : <dynamic>[],
      });
    }
    return result;
  }

  Future<AccountSnapshot> fetchSnapshot(AppConfig config) async {
    final warnings = <String>[];
    final userId = config.userId;

    final dataJson = await client.postJson('GetUserDataApi', <String, dynamic>{
      'userId': userId,
    }, config);
    final rawUserData = _map(dataJson['userData']);
    if (rawUserData == null || rawUserData.isEmpty) {
      throw ApiException(
        'GetUserDataApi: missing player data',
        api: 'GetUserDataApi',
        details: dataJson.toString(),
      );
    }
    final userData = Map<String, dynamic>.from(rawUserData);
    final banState = dataJson['banState'] is num
        ? (dataJson['banState'] as num).toInt()
        : null;
    if (banState != null) userData['banState'] = banState;
    final userAll = <String, dynamic>{
      'userData': <dynamic>[userData],
    };

    final characterJson = await _optional(
      'GetUserCharacterApi',
      <String, dynamic>{'userId': userId},
      config,
      warnings,
    );
    userAll['userCharacterList'] = _mapList(
      characterJson?['userCharacterList'],
    );

    final optionJson = await _optional(
      'GetUserOptionApi',
      <String, dynamic>{'userId': userId},
      config,
      warnings,
    );
    final option = _map(optionJson?['userOption']);
    if (option != null) userAll['userOption'] = <dynamic>[option];

    final extendJson = await _optional(
      'GetUserExtendApi',
      <String, dynamic>{'userId': userId},
      config,
      warnings,
    );
    final extend = _map(extendJson?['userExtend']);
    if (extend != null) userAll['userExtend'] = <dynamic>[extend];

    final ratingJson = await _optional(
      'GetUserRatingApi',
      <String, dynamic>{'userId': userId},
      config,
      warnings,
    );
    final rating =
        _map(ratingJson?['userRating']) ??
        _defaultRating((userData['playerRating'] as num?)?.toInt() ?? 0);
    userAll['userRatingList'] = <dynamic>[rating];

    userAll['userItemList'] = await _fetchItems(config, warnings);
    userAll['userMusicDetailList'] = await _fetchMusic(config, warnings);
    userAll['userMapList'] = await _fetchMaps(config, warnings);
    userAll['userFavoriteList'] = await _fetchFavorites(config, warnings);

    final intimateJson = await _optional(
      'GetUserIntimateApi',
      <String, dynamic>{'userId': userId},
      config,
      warnings,
    );
    if (intimateJson != null) {
      userAll['userIntimateList'] = _mapList(intimateJson['userIntimateList']);
    }

    return AccountSnapshot(
      userAll: userAll,
      warnings: warnings,
      refreshedAt: DateTime.now(),
      banState: banState,
    );
  }

  Future<int> upsertUserAll(
    AppConfig config, {
    required int loginId,
    required int loginDateTime,
    required Map<String, dynamic> userAll,
    List<Map<String, dynamic>> playlogList = const <Map<String, dynamic>>[],
  }) async {
    final json = await client.postJson(
      'UpsertUserAllApi',
      <String, dynamic>{
        'userId': config.userId,
        'playlogId': loginId,
        'isEventMode': false,
        'isFreePlay': false,
        'loginDateTime': loginDateTime,
        'userPlaylogList': playlogList,
        'upsertUserAll': userAll,
      },
      config,
      timeout: const Duration(seconds: 60),
    );
    final code = GameClient.asInt(json['returnCode']);
    if (code != 1) {
      throw ApiException(
        'UpsertUserAllApi returnCode=$code',
        api: 'UpsertUserAllApi',
        details: jsonEncode(json),
      );
    }
    return code;
  }
}
