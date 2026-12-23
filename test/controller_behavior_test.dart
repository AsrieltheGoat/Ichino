import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ichino/models/account_snapshot.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/services/game_client.dart';
import 'package:ichino/services/ichino_cipher.dart';
import 'package:ichino/services/mai_repository.dart';
import 'package:ichino/services/poweron_client.dart';
import 'package:ichino/services/song_alias_service.dart';
import 'package:ichino/state/app_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CountingPowerOnClient extends PowerOnClient {
  int calls = 0;

  @override
  Future<PowerOnResult> send(AppConfig config) async {
    calls++;
    return const PowerOnResult(
      stat: 1,
      uri: 'http://should.not.be.used/',
      host: 'should.not.be.used',
      regionId: 999,
      regionName: 'WRONG',
      placeId: 999,
      placeName: 'WRONG',
      token: 'WRONG',
      allnetId: 'WRONG',
      raw: <String, String>{},
    );
  }
}

class _StaticRepository extends MaiRepository {
  _StaticRepository() : super(GameClient());

  @override
  Future<AccountSnapshot> fetchSnapshot(AppConfig config) async =>
      AccountSnapshot(
        userAll: <String, dynamic>{
          'userData': <dynamic>[
            <String, dynamic>{
              'userId': config.userId,
              'userName': '测试玩家',
              'iconId': 0,
              'playerRating': 0,
            },
          ],
          'userRatingList': <dynamic>[
            <String, dynamic>{'rating': 0},
          ],
          'userItemList': <dynamic>[],
          'userMusicDetailList': <dynamic>[],
        },
        warnings: const <String>[],
        refreshedAt: DateTime(2026, 1, 1),
      );
}

class _FakeSongAliasService extends SongAliasService {
  int calls = 0;

  @override
  Future<Map<int, List<String>>> fetch() async {
    calls++;
    return <int, List<String>>{
      8: <String>['真爱歌', '真爱'],
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('legacy title_server_config migrates into v2 on init', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'title_server_config': jsonEncode(<String, dynamic>{
        'titleServerUrl': 'https://maimai-gm.wahlap.com:42081/Maimai2Servlet',
        'aesKey': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        'aesIv': 'iiiiiiiiiiiiiiii',
        'obfuscateParam': '8bF76dE9',
        'apiVersion': '1.55',
        'clientId': 'A63E01C2805',
        'regionId': 1,
        'placeId': 1403,
        'regionName': '北京',
        'placeName': '测试店',
        'aimeUrl': 'http://ai.sys-allnet.cn/wc_aime/api/get_data',
        'aimeSalt': 'legacy-salt',
      }),
    });
    final controller = AppController();
    await controller.init();
    expect(
      controller.config.serverBaseUrl,
      'https://maimai-gm.wahlap.com:42081/Maimai2Servlet',
    );
    expect(controller.config.httpHeaderEncryption, '1.55');
    expect(controller.config.clientId, 'A63E01C2805');
    expect(controller.config.regionName, '北京');
    expect(controller.config.chimeSalt, 'legacy-salt');
    final prefs = await SharedPreferences.getInstance();
    final persisted = prefs.getString('ichino.config.v2');
    expect(persisted, isNotNull);
    final restored = AppConfig.fromJson(
      jsonDecode(persisted!) as Map<String, dynamic>,
    );
    expect(restored.placeId, 1403);

    controller.dispose();
  });

  test('standard ticket is limited to one per request', () async {
    final controller = AppController();
    final result = await controller.issueTicket(ticketId: 2, quantity: 2);
    expect(result.ok, isFalse);
    expect(result.message, contains('1 regular ticket'));
    controller.dispose();
  });

  test(
    'login does not invoke PowerOn even when legacy usePowerOn is true',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final counter = _CountingPowerOnClient();
      late AppConfig activeConfig;

      final mock = MockClient((request) async {
        expect(
          request.url.toString(),
          endsWith(
            IchinoCipher.obfuscate('UserLoginApi', activeConfig.obfuscateParam),
          ),
        );
        return http.Response.bytes(
          IchinoCipher.encodeGameRequest(<String, dynamic>{
            'returnCode': 1,
            'loginId': 77,
            'loginDateTime': 1700000000,
          }, activeConfig),
          200,
          headers: <String, String>{
            'set-cookie': 'JSESSIONID=testcookie; Path=/',
          },
        );
      });

      final controller = AppController(
        gameClient: GameClient(httpClient: mock),
        repository: _StaticRepository(),
        powerOnClient: counter,
      );
      await controller.init();
      activeConfig = controller.config.copyWith(
        serverBaseUrl: IchinoDefaults.serverBaseUrl,
        aesKey: IchinoDefaults.aesKey,
        aesIv: IchinoDefaults.aesIv,
        obfuscateParam: IchinoDefaults.obfuscateParam,
        httpHeaderEncryption: IchinoDefaults.httpHeaderEncryption,
        userId: 123456,
        accessCode: '12345678901234567890',
        clientId: 'CLIENT-1',
        regionId: 1,
        placeId: 1,
        powerOnUrl: 'http://poweron.local/net/initialize',
        powerOnVersion: '1.60',
        usePowerOn: true,
      );
      await controller.updateConfig(activeConfig);

      final ok = await controller.login();
      expect(ok, isTrue);
      expect(counter.calls, 0);
      expect(controller.inCooldown, isTrue);

      final result = await controller.powerOnFetch();
      expect(counter.calls, 1);
      expect(result, isNotNull);
      // Wait for confirmation before saving the PowerOn response.
      expect(
        controller.config.serverBaseUrl,
        isNot('http://should.not.be.used/'),
      );
      expect(controller.config.regionId, 1);
      expect(await controller.applyPowerOnResult(result!), isTrue);
      expect(controller.config.serverBaseUrl, activeConfig.serverBaseUrl);
      expect(controller.config.regionId, 999);
      expect(controller.config.regionName, 'WRONG');
      expect(controller.config.placeId, 999);
      expect(controller.config.placeName, 'WRONG');
      expect(controller.config.token, 'WRONG');

      controller.dispose();
    },
  );

  test(
    'logout does not replace saved token with logout response token',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      late AppConfig activeConfig;
      final mock = MockClient((request) async {
        final url = request.url.toString();
        final loginHash = IchinoCipher.obfuscate(
          'UserLoginApi',
          activeConfig.obfuscateParam,
        );
        final logoutHash = IchinoCipher.obfuscate(
          'UserLogoutApi',
          activeConfig.obfuscateParam,
        );
        if (url.endsWith(loginHash)) {
          return http.Response.bytes(
            IchinoCipher.encodeGameRequest(<String, dynamic>{
              'returnCode': 1,
              'loginId': 77,
              'loginDateTime': 1700000000,
            }, activeConfig),
            200,
            headers: <String, String>{
              'set-cookie': 'JSESSIONID=testcookie; Path=/',
            },
          );
        }
        if (url.endsWith(logoutHash)) {
          return http.Response.bytes(
            IchinoCipher.encodeGameRequest(<String, dynamic>{
              'returnCode': 1,
              'token': 'logout-new-token',
            }, activeConfig),
            200,
          );
        }
        fail('unexpected request: $url');
      });
      final controller = AppController(
        gameClient: GameClient(httpClient: mock),
        repository: _StaticRepository(),
        songAliasService: _FakeSongAliasService(),
      );
      await controller.init();
      activeConfig = controller.config.copyWith(
        serverBaseUrl: IchinoDefaults.serverBaseUrl,
        aesKey: IchinoDefaults.aesKey,
        aesIv: IchinoDefaults.aesIv,
        obfuscateParam: IchinoDefaults.obfuscateParam,
        httpHeaderEncryption: IchinoDefaults.httpHeaderEncryption,
        userId: 123456,
        accessCode: '12345678901234567890',
        clientId: 'CLIENT-1',
        regionId: 1,
        placeId: 1,
        token: 'login-token',
      );
      await controller.updateConfig(activeConfig);
      expect(await controller.login(), isTrue);
      expect(controller.config.token, 'login-token');
      expect(controller.session, isNotNull);

      expect(await controller.logout(), isTrue);
      expect(controller.session, isNull);
      expect(controller.config.token, 'login-token');
      final prefs = await SharedPreferences.getInstance();
      final persisted = AppConfig.fromJson(
        jsonDecode(prefs.getString('ichino.config.v2')!)
            as Map<String, dynamic>,
      );
      expect(persisted.token, 'login-token');

      controller.dispose();
    },
  );

  test('controller stays idle without periodic notifications', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final controller = AppController(songAliasService: _FakeSongAliasService());
    await controller.init();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    var notifications = 0;
    controller.addListener(() => notifications++);
    await Future<void>.delayed(const Duration(milliseconds: 850));

    expect(notifications, 0);
    controller.dispose();
  });

  test('song aliases are fetched and cached at startup', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final service = _FakeSongAliasService();
    final controller = AppController(songAliasService: service);
    await controller.init();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.songAliases[8], <String>['真爱歌', '真爱']);
    expect(service.calls, 1);
    await controller.refreshSongAliases();
    expect(service.calls, 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('ichino.songAliases.v1'), contains('真爱歌'));
    controller.dispose();
  });
}
