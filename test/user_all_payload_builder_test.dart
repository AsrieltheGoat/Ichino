import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/models/account_snapshot.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/models/session.dart';
import 'package:ichino/services/game_client.dart';
import 'package:ichino/services/mai_repository.dart';
import 'package:ichino/services/song_alias_service.dart';
import 'package:ichino/services/user_all_payload_builder.dart';
import 'package:ichino/state/app_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _server = 'https://maimai-gm.wahlap.com:42081/Maimai2Servlet/';

AppConfig _config() => const AppConfig(
  serverBaseUrl: _server,
  aesKey: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
  aesIv: 'iiiiiiiiiiiiiiii',
  obfuscateParam: 'E1eB3DfD',
  httpHeaderEncryption: '1.60',
  userId: 134967694,
  accessCode: '',
  clientId: 'A63E01C3047',
  regionId: 1,
  regionName: '北京',
  placeId: 1403,
  placeName: '插电北京王府井银泰店',
  token: 'aime-token',
);

Map<String, dynamic> _userData() => <String, dynamic>{
  'userId': 134967694,
  'userName': 'JVMTI',
  'friendCode': '1234567890123456',
  'nameplateId': 1,
  'trophyId': 2,
  'cmLastEmoneyBrand': 1,
  'cmLastEmoneyCredit': 2,
  'playCount': 5,
  'currentPlayCount': 2,
  'playerRating': 13842,
  'point': 100,
  'totalPoint': 100,
  'charaSlot': <int>[1, 2, 3],
  'banState': 0,
  'lastRomVersion': '1.60.00',
  'gradeRating': 12000,
  'gradeRank': 1,
};

AccountSnapshot _snapshot({List<Map<String, dynamic>>? items}) =>
    AccountSnapshot(
      userAll: <String, dynamic>{
        'userData': <dynamic>[_userData()],
        'userExtend': <dynamic>[
          <String, dynamic>{'ext': 1},
        ],
        'userOption': <dynamic>[
          <String, dynamic>{'tempoVolume': 5, 'noteSpeed': 3},
        ],
        'userRatingList': <dynamic>[
          <String, dynamic>{
            'rating': 13842,
            'udemae': <String, dynamic>{'winNum': 7, 'MaxLoseNum': 99},
          },
        ],
        'userChargeList': <dynamic>[
          <String, dynamic>{
            'chargeId': 2,
            'stock': 0,
            'purchaseDate': '2025-12-16 00:00:00.0',
            'validDate': '2026-03-16 00:00:00.0',
            'extNum1': 1,
          },
        ],
        'userItemList': <dynamic>[...?items],
        'userMusicDetailList': <dynamic>[],
      },
      warnings: const <String>[],
      refreshedAt: DateTime(2025, 12, 17, 0, 8, 11),
    );

class _FakeRepository extends MaiRepository {
  _FakeRepository(
    this.snapshot, {
    this.freshTickets = const [],
    this.freshCharges = const [],
  }) : super(GameClient());

  AccountSnapshot snapshot;
  final List<Map<String, dynamic>> freshTickets;
  final List<Map<String, dynamic>> freshCharges;
  Map<String, dynamic>? capturedUserAll;
  List<Map<String, dynamic>>? capturedPlaylogs;
  int? chargeTicketId;
  int? chargeLoginDateTime;
  int? chargePlayerRating;
  int? chargePlayCount;

  @override
  Future<AccountSnapshot> fetchSnapshot(AppConfig config) async => snapshot;

  @override
  Future<List<Map<String, dynamic>>> fetchItemKind(
    int kind,
    AppConfig config,
  ) async {
    if (kind == 12) {
      return freshTickets
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    return <Map<String, dynamic>>[];
  }

  @override
  Future<List<Map<String, dynamic>>> fetchUserCharge(AppConfig config) async {
    return freshCharges.map((item) => Map<String, dynamic>.from(item)).toList();
  }

  @override
  Future<ChargeTicketResult> upsertUserChargeLog(
    AppConfig config, {
    required int ticketId,
    required int loginDateTime,
    required int playerRating,
    int playCount = 0,
  }) async {
    chargeTicketId = ticketId;
    chargeLoginDateTime = loginDateTime;
    chargePlayerRating = playerRating;
    chargePlayCount = playCount;
    return ChargeTicketResult(
      returnCode: 1,
      userCharge: <String, dynamic>{
        'chargeId': ticketId,
        'stock': 1,
        'purchaseDate': '2025-12-17 00:00:00.0',
        'validDate': '2026-03-17 04:00:00',
      },
    );
  }

  @override
  Future<int> upsertUserAll(
    AppConfig config, {
    required int loginId,
    required int loginDateTime,
    required Map<String, dynamic> userAll,
    List<Map<String, dynamic>> playlogList = const <Map<String, dynamic>>[],
  }) async {
    capturedUserAll = userAll;
    capturedPlaylogs = playlogList;
    return 1;
  }
}

class _FakeGameClient extends GameClient {
  int logoutCalls = 0;

  @override
  Future<LogoutResult> logout(AppConfig config, UserSession session) async {
    logoutCalls++;
    return const LogoutResult(
      returnCode: 1,
      token: 'logged-out-token',
      raw: <String, dynamic>{},
    );
  }
}

class _NoopSongAliasService extends SongAliasService {
  @override
  Future<Map<int, List<String>>> fetch() async => <int, List<String>>{};
}

Future<(AppController, _FakeRepository)> _controllerFor(
  AccountSnapshot snapshot, {
  List<Map<String, dynamic>> freshTickets = const [],
  List<Map<String, dynamic>> freshCharges = const [],
}) async {
  final config = _config();
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  final session = UserSession(
    userId: config.userId,
    accessCode: '',
    loginId: 88,
    loginDateTime: nowMs ~/ 1000 - 120,
    loginAtMs: nowMs - 120000,
    regionId: config.regionId,
    placeId: config.placeId,
    clientId: config.clientId,
    token: config.token,
    cookies: const <String, String>{},
    fingerprint: config.sessionFingerprint,
  );
  SharedPreferences.setMockInitialValues(<String, Object>{
    'ichino.config.v2': jsonEncode(config.toJson()),
    'ichino.session.v2': session.toStorageJson(),
  });
  final repository = _FakeRepository(
    snapshot,
    freshTickets: freshTickets,
    freshCharges: freshCharges,
  );
  final controller = AppController(
    gameClient: _FakeGameClient(),
    repository: repository,
    songAliasService: _NoopSongAliasService(),
  );
  await controller.init();
  await Future<void>.delayed(const Duration(milliseconds: 20));
  return (controller, repository);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('payload builder sanitizes user data and fills list flags', () {
    final builder = UserAllPayloadBuilder(_config());
    final packet = builder.build(
      userId: 134967694,
      loginId: 88,
      loginDateTime: 1700000000,
      userAll: _snapshot().userAll,
    );
    final upsert = packet['upsertUserAll'] as Map<String, dynamic>;
    final userData = (upsert['userData'] as List).first as Map<String, dynamic>;

    for (final key in <String>[
      'friendCode',
      'nameplateId',
      'trophyId',
      'cmLastEmoneyBrand',
      'cmLastEmoneyCredit',
    ]) {
      expect(userData.containsKey(key), isFalse, reason: key);
    }
    expect(userData['accessCode'], '');
    expect(userData['isNetMember'], 1);
    expect(userData['playCount'], 6);
    expect(userData['currentPlayCount'], 3);
    expect(userData['lastGameId'], 'SDGB');
    expect(userData['lastPlaceId'], 1403);
    expect(userData['lastClientId'], 'A63E01C3047');
    expect(userData['dateTime'], 1700000000);

    final option = (upsert['userOption'] as List).first as Map<String, dynamic>;
    expect(option.containsKey('tempoVolume'), isFalse);
    expect(option['noteSpeed'], 3);

    final rating =
        (upsert['userRatingList'] as List).first as Map<String, dynamic>;
    final udemae = rating['udemae'] as Map<String, dynamic>;
    expect(udemae.containsKey('MaxLoseNum'), isFalse);
    expect(udemae['winNum'], 7);

    expect(upsert['isNewItemList'], '');
    expect(upsert['isNewMusicDetailList'], '0');
    expect(upsert['isNewCharacterList'], '');
    expect(packet['userPlaylogList'], hasLength(1));
    final charge =
        (upsert['userChargeList'] as List).first as Map<String, dynamic>;
    expect(charge.containsKey('extNum1'), isFalse);
    expect(charge['stock'], 0);
  });

  test('item diffs mark new rows with 1 and existing updates with 0', () {
    final diff = UserAllPayloadBuilder.diffItemList(
      baseline: <Map<String, dynamic>>[
        <String, dynamic>{
          'itemKind': 2,
          'itemId': 10,
          'stock': 0,
          'isValid': true,
        },
        <String, dynamic>{
          'itemKind': 1,
          'itemId': 20,
          'stock': 1,
          'isValid': true,
        },
      ],
      current: <Map<String, dynamic>>[
        <String, dynamic>{
          'itemKind': 1,
          'itemId': 20,
          'stock': 1,
          'isValid': true,
        },
        <String, dynamic>{
          'itemKind': 2,
          'itemId': 10,
          'stock': 2,
          'isValid': true,
        },
        <String, dynamic>{
          'itemKind': 12,
          'itemId': 2,
          'stock': 1,
          'isValid': true,
        },
      ],
    );
    expect(diff.flags, '01');
    expect(diff.items, hasLength(2));
    expect(diff.items[0]['itemId'], 10);
    expect(diff.items[1]['itemKind'], 12);
  });

  test('issuing a paid ticket uses UpsertUserChargelogApi and updates guard', () async {
    final (controller, repository) = await _controllerFor(_snapshot());
    addTearDown(controller.dispose);

    final result = await controller.issueTicket(ticketId: 2, quantity: 1);

    expect(
      result.ok,
      isTrue,
      reason:
          '${result.message} | gate=${controller.writeBlockedReason()} | logs=${controller.logs.map((e) => '${e.title}:${e.message}').join('; ')}',
    );
    expect(repository.capturedUserAll, isNull);
    expect(repository.chargeTicketId, 2);
    expect(repository.chargeLoginDateTime, isNotNull);
    expect(repository.chargePlayerRating, 13842);
    expect(repository.chargePlayCount, 5);
    expect(controller.snapshot?.blockingTickets, hasLength(1));
    expect(controller.snapshot?.blockingTickets.single['itemId'], 2);
    expect(controller.snapshot?.blockingTickets.single['stock'], 1);
    expect((controller.gameClient as _FakeGameClient).logoutCalls, 0);
  });

  test(
    'paid ticket guard blocks when fresh userCharge already has stock',
    () async {
      final (controller, repository) = await _controllerFor(
        _snapshot(),
        freshCharges: <Map<String, dynamic>>[
          <String, dynamic>{
            'chargeId': 3,
            'stock': 1,
            'purchaseDate': '2025-12-17 00:00:00.0',
            'validDate': '2026-03-17 04:00:00',
          },
        ],
      );
      addTearDown(controller.dispose);

      final result = await controller.issueTicket(ticketId: 2, quantity: 1);

      expect(result.ok, isFalse);
      expect(result.blockedByTickets, isTrue);
      expect(repository.chargeTicketId, isNull);
      expect(repository.capturedUserAll, isNull);
    },
  );

  test('issuing a new collectible sends isNewItemList=1 and sanitized payload', () async {
    final (controller, repository) = await _controllerFor(_snapshot());
    addTearDown(controller.dispose);

    final result = await controller.issueCollection(
      kind: 3,
      itemId: 20,
      quantity: 1,
    );

    expect(
      result.ok,
      isTrue,
      reason:
          '${result.message} | gate=${controller.writeBlockedReason()} | logs=${controller.logs.map((e) => '${e.title}:${e.message}').join('; ')}',
    );
    final userAll = repository.capturedUserAll!;
    expect(userAll['isNewItemList'], '1');
    final items = (userAll['userItemList'] as List)
        .cast<Map<String, dynamic>>();
    expect(items, hasLength(1));
    expect(items.single['itemKind'], 3);
    expect(items.single['itemId'], 20);
    expect(items.single['stock'], 1);
    expect(items.single['isValid'], isTrue);

    final userData =
        (userAll['userData'] as List).first as Map<String, dynamic>;
    expect(userData.containsKey('friendCode'), isFalse);
    expect(userData['accessCode'], '');
    expect(userData['playCount'], 6);
    expect(
      (userAll['userMusicDetailList'] as List).first,
      isA<Map<String, dynamic>>(),
    );
    expect(userAll['isNewMusicDetailList'], '0');
    expect(repository.capturedPlaylogs, hasLength(1));
    expect((controller.gameClient as _FakeGameClient).logoutCalls, 1);
    expect(controller.isLoggedIn, isFalse);
    expect(controller.snapshot, isNull);
    expect(result.message, contains('Logged out automatically'));
  });

  test('issuing a collectible already on server sends isNewItemList=0', () async {
    final (controller, repository) = await _controllerFor(
      _snapshot(
        items: <Map<String, dynamic>>[
          <String, dynamic>{
            'itemKind': 2,
            'itemId': 10,
            'stock': 0,
            'isValid': false,
          },
        ],
      ),
    );
    addTearDown(controller.dispose);

    final result = await controller.issueCollection(
      kind: 2,
      itemId: 10,
      quantity: 2,
    );

    expect(
      result.ok,
      isTrue,
      reason:
          '${result.message} | gate=${controller.writeBlockedReason()} | logs=${controller.logs.map((e) => '${e.title}:${e.message}').join('; ')}',
    );
    final userAll = repository.capturedUserAll!;
    expect(userAll['isNewItemList'], '0');
    final items = (userAll['userItemList'] as List)
        .cast<Map<String, dynamic>>();
    expect(items, hasLength(1));
    expect(items.single['itemKind'], 2);
    expect(items.single['itemId'], 10);
    expect(items.single['stock'], 2);
    expect((controller.gameClient as _FakeGameClient).logoutCalls, 1);
    expect(controller.isLoggedIn, isFalse);
  });
}
