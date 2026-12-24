import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ichino/models/account_preview.dart';
import 'package:ichino/models/account_snapshot.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/services/aime_login_client.dart';
import 'package:ichino/services/card_login_client.dart';
import 'package:ichino/services/game_client.dart';
import 'package:ichino/services/ichino_cipher.dart';
import 'package:ichino/services/mai_repository.dart';
import 'package:ichino/state/app_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _qrPayload =
    '0123456789ABCDEF0123456789ABCDEF'
    '0123456789ABCDEF0123456789ABCDEF';
const String _qr =
    'SGWC'
    'MAID'
    '261216203000$_qrPayload';

AppConfig _config() => AppConfig(
  serverBaseUrl: 'http://127.0.0.1:8080/Maimai2Servlet/',
  aesKey: List<String>.filled(32, 'k').join(),
  aesIv: List<String>.filled(16, 'i').join(),
  obfuscateParam: 'E1eB3DfD',
  httpHeaderEncryption: '1.60',
  clientId: 'A63E01C3047',
  regionId: 1,
  placeId: 1007,
);

class _FakeAimeClient extends AimeLoginClient {
  int calls = 0;
  String? lastInput;
  AimeLoginResult result = const AimeLoginResult(
    success: true,
    errorId: 0,
    userId: 123456789,
    token: 'aime-token',
  );
  Object? error;

  @override
  Future<AimeLoginResult> login(
    AppConfig config,
    String qrInput, {
    DateTime? now,
  }) async {
    calls++;
    lastInput = qrInput;
    if (error != null) throw error!;
    return result;
  }
}

class _FakeCardClient extends CardLoginClient {
  @override
  Future<({int userId, String accessCode})> lookup(
    AppConfig config,
    CardRequest request,
  ) async => (userId: 123456789, accessCode: '01020304050607080910');
}

class _FakeGameClient extends GameClient {
  final List<String> calls = <String>[];
  AccountPreview preview = const AccountPreview(
    userId: 123456789,
    userName: '测试玩家',
    isLogin: false,
    playerRating: 15000,
  );
  Object? previewError;
  AppConfig? lastLoginConfig;
  int? previewUserId;
  String? previewToken;

  @override
  Future<AccountPreview> getUserPreview(
    AppConfig config, {
    required int userId,
    required String token,
  }) async {
    calls.add('GetUserPreviewApi');
    previewUserId = userId;
    previewToken = token;
    if (previewError != null) throw previewError!;
    return preview;
  }

  @override
  Future<LoginResult> login(AppConfig config, {int? nowSeconds}) async {
    calls.add('UserLoginApi');
    lastLoginConfig = config;
    return const LoginResult(
      returnCode: 1,
      loginId: 88,
      loginDateTime: 1700000000,
      raw: <String, dynamic>{},
    );
  }
}

AccountSnapshot _testSnapshot() => AccountSnapshot(
  userAll: <String, dynamic>{
    'userData': <dynamic>[
      <String, dynamic>{
        'userId': 123456789,
        'userName': '测试玩家',
        'iconId': 321,
        'playerRating': 15000,
        'playCount': 8,
        'currentPlayCount': 2,
      },
    ],
    'userRatingList': <dynamic>[
      <String, dynamic>{'rating': 15000},
    ],
    'userItemList': <dynamic>[],
    'userMusicDetailList': <dynamic>[],
  },
  warnings: const <String>[],
  refreshedAt: DateTime(2026, 1, 1),
);

class _FakeRepository extends MaiRepository {
  _FakeRepository(this.snapshot) : super(GameClient());

  AccountSnapshot snapshot;
  int fetchCalls = 0;

  @override
  Future<AccountSnapshot> fetchSnapshot(AppConfig config) async {
    fetchCalls++;
    return snapshot;
  }
}

Future<AppController> _boot({
  required _FakeAimeClient aime,
  required _FakeGameClient game,
  _FakeRepository? repository,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final controller = AppController(
    gameClient: game,
    aimeClient: aime,
    cardClient: _FakeCardClient(),
    repository: repository ?? _FakeRepository(_testSnapshot()),
  );
  await controller.init();
  await controller.updateConfig(_config());
  return controller;
}

Map<String, dynamic> _decodeGameRequest(
  http.Request request,
  AppConfig config,
) {
  final plain = IchinoCipher.aesCbcPkcs7Decrypt(
    utf8.encode(config.aesKey),
    utf8.encode(config.aesIv),
    request.bodyBytes,
  );
  final inflated = ZLibDecoder(raw: true)
      .convert(plain.sublist(2, plain.length - 4));
  return jsonDecode(utf8.decode(inflated)) as Map<String, dynamic>;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('card preview upgrades using the card code without a stale QR token', () async {
    final aime = _FakeAimeClient();
    final game = _FakeGameClient();
    final controller = await _boot(aime: aime, game: game);
    addTearDown(controller.dispose);
    await controller.updateConfig(_config().copyWith(token: 'previous-token'));
    final card = CardRequest(CardMethod.aime, 'ab' * 88);
    expect(await controller.loginWithCard(card, previewMode: true), isTrue);
    expect(aime.calls, 0);
    expect(game.calls, ['GetUserPreviewApi']);
    expect(game.previewToken, isEmpty);
    expect(controller.isPreviewOnly, isTrue);
    expect(await controller.loginFromPreview(), isTrue);
    expect(game.lastLoginConfig?.accessCode, '01020304050607080910');
    expect(controller.session?.token, isEmpty);
    expect(controller.session?.userId, 123456789);
  });

  test('a mismatched card preview cannot start a game session', () async {
    final game = _FakeGameClient()
      ..preview = const AccountPreview(userId: 7, userName: 'Other', isLogin: false);
    final controller = await _boot(aime: _FakeAimeClient(), game: game);
    addTearDown(controller.dispose);
    final card = CardRequest(CardMethod.banapass, '01020304050607080910', serial: '12345678');
    expect(await controller.loginWithCard(card), isFalse);
    expect(game.calls, ['GetUserPreviewApi']);
    expect(controller.session, isNull);
    expect(controller.preview, isNull);
    expect(controller.config.accessCode, isEmpty);
  });

  test(
    'GameClient getUserPreview posts preview fields and parses result',
    () async {
      final config = _config().copyWith(
        userId: 123456789,
        accessCode: '',
        token: 'aime-token',
      );
      late http.Request captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response.bytes(
          IchinoCipher.encodeGameRequest(<String, dynamic>{
            'userId': 123456789,
            'userName': '测试玩家',
            'isLogin': false,
            'playerRating': 15000,
            'lastLoginDate': '2026-12-16 20:00:00',
            'lastPlayDate': '2026-12-16 19:30:00',
            'isNetMember': true,
            'banState': 0,
            'errorId': 0,
          }, config),
          200,
        );
      });
      final game = GameClient(httpClient: mock);

      final preview = await game.getUserPreview(
        config,
        userId: 123456789,
        token: 'aime-token',
      );

      expect(
        captured.url.toString(),
        endsWith(
          IchinoCipher.obfuscate('GetUserPreviewApi', config.obfuscateParam),
        ),
      );
      expect(
        captured.headers['user-agent'],
        IchinoCipher.userAgent(
          'GetUserPreviewApi',
          config.obfuscateParam,
          123456789,
          config.clientId,
        ),
      );
      final body = _decodeGameRequest(captured, config);
      expect(body, <String, dynamic>{
        'userId': 123456789,
        'segaIdAuthKey': '',
        'token': 'aime-token',
        'clientId': 'A63E01C3047',
      });
      expect(preview.userName, '测试玩家');
      expect(preview.playerRating, 15000);
      expect(preview.isNetMember, isTrue);
      expect(preview.lastLoginDate, '2026-12-16 20:00:00');
    },
  );

  test('Preview mode only calls GetUserPreviewApi and blocks writes', () async {
    final aime = _FakeAimeClient();
    final game = _FakeGameClient();
    final controller = await _boot(aime: aime, game: game);
    addTearDown(controller.dispose);

    final ok = await controller.loginWithQr(_qr, previewMode: true);

    expect(ok, isTrue);
    expect(aime.calls, 1);
    expect(aime.lastInput, _qr);
    expect(game.calls, <String>['GetUserPreviewApi']);
    expect(game.previewUserId, 123456789);
    expect(game.previewToken, 'aime-token');
    expect(controller.isLoggedIn, isFalse);
    expect(controller.isPreviewOnly, isTrue);
    expect(controller.preview?.userName, '测试玩家');
    expect(controller.preview?.playerRating, 15000);
    expect(controller.snapshot, isNull);
    expect(controller.config.userId, 123456789);
    expect(controller.config.accessCode, '');
    expect(controller.config.token, 'aime-token');
    expect(controller.writeBlockedReason(), contains('Preview'));
    expect(await controller.refreshSnapshot(), isFalse);
    expect(game.calls, <String>['GetUserPreviewApi']);

    final prefs = await SharedPreferences.getInstance();
    final persisted = AppConfig.fromJson(
      jsonDecode(prefs.getString('ichino.config.v2')!) as Map<String, dynamic>,
    );
    expect(persisted.userId, 123456789);
    expect(persisted.accessCode, '');
    expect(persisted.token, 'aime-token');
    expect(prefs.getString('ichino.session.v2'), isNull);
  });

  test(
    'Preview state can be upgraded with UserLoginApi and cooldown',
    () async {
      final aime = _FakeAimeClient();
      final game = _FakeGameClient();
      final controller = await _boot(aime: aime, game: game);
      addTearDown(controller.dispose);

      expect(await controller.loginWithQr(_qr, previewMode: true), isTrue);
      expect(controller.isPreviewOnly, isTrue);

      final upgraded = await controller.loginFromPreview();

      expect(upgraded, isTrue);
      expect(game.calls, <String>['GetUserPreviewApi', 'UserLoginApi']);
      expect(game.lastLoginConfig?.userId, 123456789);
      expect(game.lastLoginConfig?.accessCode, '');
      expect(game.lastLoginConfig?.token, 'aime-token');
      expect(controller.isLoggedIn, isTrue);
      expect(controller.isPreviewOnly, isFalse);
      expect(controller.preview, isNull);
      expect(controller.inCooldown, isTrue);
      expect(controller.session?.userId, 123456789);
      expect(controller.session?.accessCode, '');
      expect(controller.session?.loginId, 88);
      expect(controller.writeBlockedReason(), contains('60 seconds'));
    },
  );

  test(
    'normal QR login calls Preview then UserLoginApi and syncs immediately',
    () async {
      final aime = _FakeAimeClient();
      final game = _FakeGameClient();
      final repository = _FakeRepository(_testSnapshot());
      final controller = await _boot(
        aime: aime,
        game: game,
        repository: repository,
      );
      addTearDown(controller.dispose);

      final ok = await controller.loginWithQr(_qr);

      expect(ok, isTrue);
      expect(game.calls, <String>['GetUserPreviewApi', 'UserLoginApi']);
      expect(controller.isLoggedIn, isTrue);
      expect(controller.isPreviewOnly, isFalse);
      expect(controller.inCooldown, isTrue);
      expect(controller.session?.userId, 123456789);
      expect(controller.session?.token, 'aime-token');
      expect(game.lastLoginConfig?.accessCode, '');
      expect(game.lastLoginConfig?.token, 'aime-token');

      // Fetch account data immediately after login so the player icon and profile appear during cooldown.
      expect(repository.fetchCalls, 1);
      expect(controller.snapshot, isNotNull);
      expect(controller.snapshot?.userName, '测试玩家');
      expect(controller.snapshot?.userIconId, 321);
      expect(controller.logs.any((log) => log.title == 'Account data synced'), isTrue);

      // Get requests still work during cooldown.
      expect(await controller.refreshSnapshot(), isTrue);
      expect(repository.fetchCalls, 2);
      expect(controller.writeBlockedReason(), contains('60 seconds'));
    },
  );

  test(
    'normal QR login stops at Preview when account is already playing',
    () async {
      final aime = _FakeAimeClient();
      final game = _FakeGameClient()
        ..preview = const AccountPreview(
          userId: 123456789,
          userName: '测试玩家',
          isLogin: true,
          playerRating: 15000,
        );
      final controller = await _boot(aime: aime, game: game);
      addTearDown(controller.dispose);

      final ok = await controller.loginWithQr(_qr);

      expect(ok, isTrue);
      expect(game.calls, <String>['GetUserPreviewApi']);
      expect(controller.isLoggedIn, isFalse);
      expect(controller.isPreviewOnly, isTrue);
      expect(controller.preview?.isLogin, isTrue);
      expect(controller.logs.first.title, 'This account is in play. Only the preview was loaded.');
      expect(controller.writeBlockedReason(), contains('Preview'));
    },
  );

  test('aimedb rejection leaves controller state untouched', () async {
    final aime = _FakeAimeClient()
      ..result = const AimeLoginResult(
        success: false,
        errorId: 57,
        userId: -1,
        token: '',
        message: 'Login rejected (errorID=57): QR code expired or already used',
      );
    final game = _FakeGameClient();
    final controller = await _boot(aime: aime, game: game);
    addTearDown(controller.dispose);

    final ok = await controller.loginWithQr(_qr, previewMode: true);

    expect(ok, isFalse);
    expect(aime.calls, 1);
    expect(game.calls, isEmpty);
    expect(controller.isLoggedIn, isFalse);
    expect(controller.isPreviewOnly, isFalse);
    expect(controller.config.userId, 0);
    expect(controller.logs.first.title, 'QR login failed');
  });

  test('invalid QR format is reported before any game request', () async {
    final aime = _FakeAimeClient()..error = const FormatException('QR data length is incorrect');
    final game = _FakeGameClient();
    final controller = await _boot(aime: aime, game: game);
    addTearDown(controller.dispose);

    final ok = await controller.loginWithQr('not-a-qr');

    expect(ok, isFalse);
    expect(game.calls, isEmpty);
    expect(controller.logs.first.title, 'Could not parse QR code');
    expect(controller.logs.first.message, contains('QR data length'));
  });

  test(
    'cooldown ticks only drive the clock, not whole-controller rebuilds',
    () async {
      final aime = _FakeAimeClient();
      final game = _FakeGameClient();
      final controller = await _boot(aime: aime, game: game);
      addTearDown(controller.dispose);

      expect(await controller.loginWithQr(_qr, previewMode: true), isTrue);
      expect(await controller.loginFromPreview(), isTrue);
      expect(controller.inCooldown, isTrue);

      var controllerNotifications = 0;
      var clockTicks = 0;
      controller.addListener(() => controllerNotifications++);
      controller.clock.addListener(() => clockTicks++);
      await Future<void>.delayed(const Duration(milliseconds: 700));

      expect(clockTicks, greaterThan(0));
      expect(controllerNotifications, 0);
    },
  );

  test('clearing Preview returns to logged-out read-only gate', () async {
    final aime = _FakeAimeClient();
    final game = _FakeGameClient();
    final controller = await _boot(aime: aime, game: game);
    addTearDown(controller.dispose);

    expect(await controller.loginWithQr(_qr, previewMode: true), isTrue);
    controller.clearPreview();

    expect(controller.preview, isNull);
    expect(controller.isPreviewOnly, isFalse);
    expect(controller.isLoggedIn, isFalse);
    expect(controller.writeBlockedReason(), 'Log in from Overview first');
  });
}
