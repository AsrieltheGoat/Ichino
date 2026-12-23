import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/models/session.dart';
import 'package:ichino/services/chime_client.dart';
import 'package:ichino/services/game_client.dart';
import 'package:ichino/services/ichino_cipher.dart';
import 'package:ichino/services/poweron_client.dart';

final AppConfig _config = AppConfig(
  serverBaseUrl: IchinoDefaults.serverBaseUrl,
  aesKey: IchinoDefaults.aesKey,
  aesIv: IchinoDefaults.aesIv,
  obfuscateParam: IchinoDefaults.obfuscateParam,
  httpHeaderEncryption: IchinoDefaults.httpHeaderEncryption,
  userId: 281474976710657,
  accessCode: '12345678901234567890',
  clientId: 'A63E-01A-000000000001',
  regionId: 3,
  placeId: 42,
  token: 'tok-1',
  powerOnUrl: 'http://poweron.local/net/initialize',
  powerOnVersion: '1.60',
  powerOnKeyChipId: 'A63E-01A-000000000001',
);

Map<String, dynamic> _decodeBody(Uint8List bytes, AppConfig config) {
  final key = Uint8List.fromList(utf8.encode(config.aesKey));
  final iv = Uint8List.fromList(utf8.encode(config.aesIv));
  final plain = IchinoCipher.aesCbcPkcs7Decrypt(key, iv, bytes);
  final deflated = plain.sublist(2, plain.length - 4);
  final inflated = ZLibDecoder(raw: true).convert(deflated);
  return jsonDecode(utf8.decode(inflated)) as Map<String, dynamic>;
}

String? _header(Map<String, String> headers, String name) {
  for (final entry in headers.entries) {
    if (entry.key.toLowerCase() == name.toLowerCase()) return entry.value;
  }
  return null;
}

void main() {
  group('GameClient', () {
    test(
      'login and logout follow endpoint, headers, cookie and frame rules',
      () async {
        final loginHash = IchinoCipher.obfuscate(
          'UserLoginApi',
          _config.obfuscateParam,
        );
        final logoutHash = IchinoCipher.obfuscate(
          'UserLogoutApi',
          _config.obfuscateParam,
        );
        final seen = <Map<String, dynamic>>[];
        final client = MockClient((request) async {
          final body = _decodeBody(request.bodyBytes, _config);
          seen.add(<String, dynamic>{
            'uri': request.url.toString(),
            'method': request.method,
            'body': body,
            'maiEncoding': _header(request.headers, 'Mai-Encoding'),
            'userAgent': _header(request.headers, 'User-Agent'),
            'contentEncoding': _header(request.headers, 'Content-Encoding'),
            'contentType': _header(request.headers, 'Content-Type'),
            'acceptEncoding': _header(request.headers, 'Accept-Encoding'),
            'charset': _header(request.headers, 'Charset'),
            'number': _header(request.headers, 'number'),
            'cookie': _header(request.headers, 'Cookie'),
          });
          if (request.url.toString().endsWith(loginHash)) {
            return http.Response.bytes(
              IchinoCipher.encodeGameRequest(<String, dynamic>{
                'returnCode': 1,
                'lastLoginDate': '2026-12-16 12:00:00.0',
                'loginCount': 5,
                'consecutiveLoginCount': 2,
                'loginId': 777,
                'loginDateTime': 1700000000,
              }, _config),
              200,
              headers: <String, String>{
                'set-cookie': 'JSESSIONID=abc123; Path=/; HttpOnly',
              },
            );
          }
          if (request.url.toString().endsWith(logoutHash)) {
            return http.Response.bytes(
              IchinoCipher.encodeGameRequest(<String, dynamic>{
                'returnCode': 1,
                'token': 'tok-after-logout',
              }, _config),
              200,
            );
          }
          return http.Response('not found', 404);
        });

        final game = GameClient(httpClient: client);
        final login = await game.login(_config, nowSeconds: 1700000000);
        expect(login.returnCode, 1);
        expect(login.loginId, 777);
        expect(login.loginDateTime, 1700000000);
        expect(game.jar.values['JSESSIONID'], 'abc123');

        expect(
          seen.single['uri'],
          'http://127.0.0.1:8080/Maimai2Servlet/$loginHash',
        );
        expect(seen.single['method'], 'POST');
        expect(seen.single['maiEncoding'], '1.60');
        expect(seen.single['contentEncoding'], 'deflate');
        expect(seen.single['userAgent'], '$loginHash#${_config.userId}');
        expect(seen.single['contentType'], 'application/json');
        expect(seen.single['acceptEncoding'], '');
        expect(seen.single['charset'], 'UTF-8');
        expect(seen.single['number'], '0');
        final loginBody = seen.single['body'] as Map<String, dynamic>;
        expect(loginBody['userId'], _config.userId);
        expect(loginBody['accessCode'], _config.accessCode);
        expect(loginBody['regionId'], 3);
        expect(loginBody['placeId'], 42);
        expect(loginBody['clientId'], _config.clientId);
        expect(loginBody['dateTime'], 1700000000);
        expect(loginBody['loginDateTime'], 1700000000);
        expect(loginBody['isContinue'], isFalse);
        expect(loginBody['genericFlag'], 0);
        expect(loginBody['token'], 'tok-1');

        final session = UserSession(
          userId: _config.userId,
          accessCode: _config.accessCode,
          loginId: login.loginId,
          loginDateTime: login.loginDateTime,
          loginAtMs: 1700000000000,
          regionId: _config.regionId,
          placeId: _config.placeId,
          clientId: _config.clientId,
          token: _config.token,
          cookies: game.jar.values,
          fingerprint: _config.sessionFingerprint,
        );
        final logout = await game.logout(_config, session);
        expect(logout.returnCode, 1);
        expect(logout.token, 'tok-after-logout');
        final logoutSeen = seen.last;
        expect(
          logoutSeen['uri'],
          'http://127.0.0.1:8080/Maimai2Servlet/$logoutHash',
        );
        expect(logoutSeen['cookie'], contains('JSESSIONID=abc123'));
        final logoutBody = logoutSeen['body'] as Map<String, dynamic>;
        expect(logoutBody['type'], 1);
        expect(logoutBody['loginDateTime'], 1700000000);
        expect(logoutBody['token'], 'tok-1');
        expect(logoutBody['userId'], _config.userId);
      },
    );

    test(
      'QR token login follows Ichino-master UserLoginApi packet defaults',
      () async {
        final tokenConfig = _config.copyWith(
          accessCode: '',
          token: 'aime-token',
        );
        late Map<String, dynamic> loginBody;
        final client = MockClient((request) async {
          loginBody = _decodeBody(request.bodyBytes, tokenConfig);
          return http.Response.bytes(
            IchinoCipher.encodeGameRequest(<String, dynamic>{
              'returnCode': 1,
              'loginId': 888,
              'loginDateTime': 1700000000,
              'lastLoginDate': '2026-12-16 20:00:00.0',
              'token': 'rotated-token',
            }, tokenConfig),
            200,
          );
        });
        final game = GameClient(httpClient: client);

        final result = await game.login(tokenConfig, nowSeconds: 1700000000);

        expect(result.loginId, 888);
        expect(loginBody['accessCode'], '');
        expect(loginBody['token'], 'aime-token');
        expect(loginBody['dateTime'], 1700000000 - 600);
        expect(loginBody['loginDateTime'], 1700000000);
        expect(loginBody['isContinue'], isFalse);
        expect(loginBody['genericFlag'], 0);
      },
    );

    test(
      'empty response raises a clear ApiException instead of FormatException',
      () async {
        final client = MockClient((request) async {
          return http.Response.bytes(const <int>[], 200);
        });
        final game = GameClient(httpClient: client);

        await expectLater(
          game.login(_config.copyWith(accessCode: '', token: 'aime-token')),
          throwsA(
            isA<ApiException>()
                .having(
                  (e) => e.message,
                  'message',
                  contains('UserLoginApi returned an empty response'),
                )
                .having((e) => e.statusCode, 'statusCode', 200),
          ),
        );
      },
    );

    test('non-success returnCode raises ApiException', () async {
      final client = MockClient((request) async {
        return http.Response.bytes(
          IchinoCipher.encodeGameRequest(<String, dynamic>{
            'returnCode': 102,
            'loginId': 0,
          }, _config),
          200,
        );
      });
      final game = GameClient(httpClient: client);
      expect(
        () => game.login(_config),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('102'),
          ),
        ),
      );
    });

    test('non-200 HTTP status raises ApiException with status', () async {
      final client = MockClient((request) async {
        return http.Response.bytes(
          IchinoCipher.encodeGameRequest(<String, dynamic>{
            'error': 'bad',
          }, _config),
          500,
        );
      });
      final game = GameClient(httpClient: client);
      expect(
        () => game.login(_config),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500)),
      );
    });
  });

  group('PowerOnClient', () {
    List<int> pad16(List<int> data) {
      final n = 16 - data.length % 16;
      return <int>[...data, ...List<int>.filled(n, n)];
    }

    Uint8List buildPowerOnReply(String text) {
      final content = <int>[...List<int>.filled(16, 0), ...utf8.encode(text)];
      return IchinoCipher.aesCbcNoPadding128(
        Uint8List.fromList(PowerOnClient.powerOnKey),
        Uint8List(16),
        pad16(content),
        encrypt: true,
      );
    }

    test('net/initialize encrypted request and response are handled', () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), 'http://poweron.local/net/initialize');
        expect(_header(request.headers, 'User-Agent'), 'SDGB;Windows/Lite');
        expect(_header(request.headers, 'Pragma'), 'DFI');
        final decryptedRequest = IchinoCipher.aesCbcNoPadding128(
          Uint8List.fromList(PowerOnClient.powerOnKey),
          Uint8List(16),
          request.bodyBytes,
        );
        final pad = decryptedRequest.last;
        final payload = decryptedRequest.sublist(
          0,
          decryptedRequest.length - pad,
        );
        expect(payload.sublist(0, 16), everyElement(0));
        expect(payload.sublist(16, 32), everyElement(0));
        final query = utf8.decode(payload.sublist(32));
        expect(
          query,
          'title_id=SDGB&title_ver=1.60&client_id=A63E-01A-000000000001',
        );
        final replyText =
            'result=1&place_id=0d02&uri1=http%3A%2F%2Fgame.local%3A9000%2F'
            '&uri2=sessionpath&name=${Uri.encodeComponent('测试店')}'
            '&nickname=${Uri.encodeComponent('昵称')}'
            '&setting=1&region0=1&region_name0=${Uri.encodeComponent('北京')}'
            '&region_name1=${Uri.encodeComponent('中国')}&region_name2=&region_name3='
            '&country=CHN&location_type=1&utc_time=2026-12-16T08%3A34%3A49Z'
            '&client_timezone=%2B0800&res_ver=3&token=tok';
        return http.Response.bytes(
          buildPowerOnReply(replyText),
          200,
          headers: <String, String>{'content-type': 'text/html; charset=utf-8'},
        );
      });
      final result = await PowerOnClient(httpClient: client).send(_config);
      expect(result.stat, 1);
      expect(result.uri, 'http://game.local:9000/sessionpath/');
      expect(result.regionId, 1);
      expect(result.regionName, '北京');
      expect(result.regionInfo, '中国 / CHN');
      expect(result.placeId, 0x0d02);
      expect(result.placeName, '测试店');
      expect(result.token, 'tok');
      expect(result.address, 'http://game.local:9000/sessionpath/');
    });

    test(
      'parseBody uses unquote UTF-8 semantics and tolerates bad escapes',
      () {
        final fields = PowerOnClient.parseBody(
          'result=1&name=${Uri.encodeComponent('北京')}'
          '&nickname=%E6%B5%8B%E8%AF%95&bad=%GG&plus=a+b',
        );
        expect(fields['result'], '1');
        expect(fields['name'], '北京');
        expect(fields['nickname'], '测试');
        expect(fields['plus'], 'a+b');
        expect(fields['bad'], '%GG');
        final malformed = PowerOnClient.parseBody('name=test%B1%B1%BE%A9');
        expect(malformed['name'], contains('\uFFFD'));
      },
    );

    test(
      'PowerOn requires KeyChipID and does not fall back to clientId',
      () async {
        final client = MockClient((request) async {
          fail('PowerOn should reject an empty KeyChipID before sending');
        });
        await expectLater(
          PowerOnClient(httpClient: client)
              .send(_config.copyWith(powerOnKeyChipId: '')),
          throwsA(
            isA<PowerOnException>().having(
              (error) => error.message,
              'message',
              contains('KeyChipID'),
            ),
          ),
        );
      },
    );

    test('result != 1 raises PowerOnException', () async {
      final client = MockClient((request) async {
        return http.Response.bytes(buildPowerOnReply('result=-2&uri='), 200);
      });
      expect(
        () => PowerOnClient(httpClient: client).send(_config),
        throwsA(isA<PowerOnException>()),
      );
    });
  });

  group('ChimeClient', () {
    test('lookup verifies SHA-256 key and alive maps to alive_check', () async {
      const salt = 's3cret';
      const config = AppConfig(
        chimeEndpoint: 'http://chime.local/wc_aime/api/get_data',
        chimeSalt: salt,
      );
      final calls = <String>[];
      final expectedKey = ChimeClient.sha256Upper('5551700000000$salt');
      final client = MockClient((request) async {
        calls.add(request.url.toString());
        if (request.url.path.endsWith('alive_check')) {
          return http.Response('alive', 200);
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['timestamp'], 1700000000);
        expect(body['qrCode'], 'prefix1234567890123456789');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'userID': 555,
            'errorID': 0,
            'timestamp': 1700000000,
            'key': expectedKey,
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });
      final chime = ChimeClient(httpClient: client);
      await chime.alive(config);
      expect(calls.last, 'http://chime.local/wc_aime/api/alive_check');
      final result = await chime.lookup(
        config,
        qrCode: 'prefix1234567890123456789',
        timestamp: 1700000000,
      );
      expect(calls.last, 'http://chime.local/wc_aime/api/get_data');
      expect(result.userId, 555);
      expect(result.errorId, 0);
      expect(result.timestampText, '1700000000');
      expect(result.key, expectedKey);
      expect(result.expectedKey, expectedKey);
      expect(result.verified, isTrue);
    });

    test('lookup with wrong salt is not verified', () async {
      const config = AppConfig(
        chimeEndpoint: 'http://chime.local/qrcode/api/get_data',
        chimeSalt: 'wrong',
      );
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'userID': 5,
            'errorID': 0,
            'timestamp': 100,
            'key': ChimeClient.sha256Upper('5100right'),
          }),
          200,
        );
      });
      final result = await ChimeClient(httpClient: client)
          .lookup(config, qrCode: '12345678901234567890', timestamp: 100);
      expect(result.userId, 5);
      expect(result.verified, isFalse);
    });
  });

  test('AppConfig defaults contain no connection info', () {
    final defaults = const AppConfig();
    expect(defaults.serverBaseUrl, isEmpty);
    expect(defaults.aesKey, isEmpty);
    expect(defaults.aesIv, isEmpty);
    expect(defaults.obfuscateParam, isEmpty);
    expect(defaults.httpHeaderEncryption, isEmpty);
    expect(defaults.userId, 0);
    expect(defaults.accessCode, isEmpty);
    expect(defaults.clientId, isEmpty);
    expect(defaults.regionId, 0);
    expect(defaults.regionName, isEmpty);
    expect(defaults.placeId, 0);
    expect(defaults.placeName, isEmpty);
    expect(defaults.token, isEmpty);
    expect(defaults.isContinue, isFalse);
    expect(defaults.genericFlag, 0);
    expect(defaults.powerOnUrl, isEmpty);
    expect(defaults.powerOnKeyChipId, isEmpty);
    expect(defaults.chimeEndpoint, isEmpty);
    expect(defaults.powerOnVersion, '1.60');
    expect(defaults.connectionErrors(), isNotEmpty);
  });

  test('AppConfig ignores legacy mutable isContinue and genericFlag', () {
    final config = AppConfig.fromJson(<String, dynamic>{
      ...const AppConfig().toJson(),
      'isContinue': true,
      'genericFlag': 7,
    });
    expect(config.isContinue, isFalse);
    expect(config.genericFlag, 0);
    expect(config.toJson()['isContinue'], isFalse);
    expect(config.toJson()['genericFlag'], 0);
  });

  test('AppConfig validates AES lengths and URLs', () {
    final errors = const AppConfig(
      aesKey: 'too-short',
      aesIv: 'short',
      serverBaseUrl: 'not-a-url',
      userId: 0,
      accessCode: '',
    ).connectionErrors();
    expect(errors, isNotEmpty);
    expect(errors.join(), contains('AES key'));
    expect(errors.join(), contains('AES IV'));
    expect(_config.connectionErrors(), isEmpty);
  });
}
