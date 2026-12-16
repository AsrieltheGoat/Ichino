import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/services/aime_login_client.dart';
import 'package:ichino/services/ichino_cipher.dart';

const String _qrPayload =
    '0123456789ABCDEF0123456789ABCDEF'
    '0123456789ABCDEF0123456789ABCDEF';
const String _qrTime = '261216203000';
final String _qr = 'SGWC${AimeLoginClient.qrGameId}$_qrTime$_qrPayload';

AppConfig _config() => AppConfig(
  serverBaseUrl: 'http://127.0.0.1:8080/Maimai2Servlet/',
  aesKey: List<String>.filled(32, 'k').join(),
  aesIv: List<String>.filled(16, 'i').join(),
  obfuscateParam: 'E1eB3DfD',
  httpHeaderEncryption: '1.60',
  clientId: 'A63E01C3047',
  placeId: 1007,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('normalizes 84-char QR tokens and QR links', () {
    expect(_qr.length, 84);
    expect(AimeLoginClient.normalizeQr('  $_qr  '), _qr);
    expect(AimeLoginClient.extractQrPayload(_qr), _qrPayload);

    final link = 'https://maimai.example/qrcode/req/${_qr.substring(4)}.html';
    expect(AimeLoginClient.normalizeQr(link), _qr);

    expect(() => AimeLoginClient.normalizeQr('short'), throwsFormatException);
    expect(
      () => AimeLoginClient.normalizeQr('XXXX${_qr.substring(4)}'),
      throwsFormatException,
    );
    expect(
      () => AimeLoginClient.normalizeQr('${_qr.substring(0, 20)}${'g' * 64}'),
      throwsFormatException,
    );
    expect(
      () => AimeLoginClient.normalizeQr('https://maimai.example/other'),
      throwsFormatException,
    );
  });

  test('builds aimedb login body and signature without Content-Type', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode(<String, dynamic>{
          'errorID': 0,
          'userID': 123456789,
          'token': 'aime-token',
        }),
        200,
      );
    });
    final config = _config();
    final service = AimeLoginClient(httpClient: client);

    final result = await service.login(
      config,
      _qr,
      now: DateTime(2026, 12, 16, 20, 30),
    );

    expect(config.fullKeychipId, 'A63E-01C30471007');
    expect(result.success, isTrue);
    expect(result.userId, 123456789);
    expect(result.token, 'aime-token');
    expect(result.errorId, 0);

    expect(
      captured.url.toString(),
      'https://ai.sys-allnet.cn/wc_aime/api/get_data',
    );
    expect(captured.headers['content-type'], isNull);
    expect(captured.headers['user-agent'], 'WC_AIME_LIB');
    expect(captured.headers['connection'], 'Keep-Alive');

    final body =
        jsonDecode(utf8.decode(captured.bodyBytes)) as Map<String, dynamic>;
    final expectedKey = IchinoCipher.sha256Hex(
      'A63E-01C30471007$_qrTime${AimeLoginClient.signKey}',
    ).toUpperCase();
    expect(body, <String, dynamic>{
      'chipID': 'A63E-01C30471007',
      'openGameID': 'MAID',
      'key': expectedKey,
      'qrCode': _qrPayload,
      'timestamp': _qrTime,
      'titlekey': 'SDGB',
    });
  });

  test('default client honors http.runWithClient test overrides', () async {
    late http.Request captured;
    final result = await http.runWithClient(
      () => AimeLoginClient().login(
        _config(),
        _qr,
        now: DateTime(2026, 12, 16, 20, 30),
      ),
      () => MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'errorID': 0,
            'userID': 42,
            'token': 'zone-token',
          }),
          200,
        );
      }),
    );

    expect(result.success, isTrue);
    expect(result.userId, 42);
    expect(result.token, 'zone-token');
    expect(
      captured.url.toString(),
      'https://ai.sys-allnet.cn/wc_aime/api/get_data',
    );
  });

  test('reports aimedb errorID rejection as a failed login result', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{'errorID': 57, 'userID': -1, 'token': ''}),
        200,
      );
    });
    final service = AimeLoginClient(httpClient: client);

    final result = await service.login(
      _config(),
      _qr,
      now: DateTime(2026, 12, 16, 20, 30),
    );

    expect(result.success, isFalse);
    expect(result.errorId, 57);
    expect(result.message, contains('errorID=57'));
  });

  test(
    'rejects invalid Keychip short codes before sending a request',
    () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        return http.Response('{}', 200);
      });
      final service = AimeLoginClient(httpClient: client);
      final invalid = _config().copyWith(clientId: 'SHORT');

      await expectLater(
        service.login(invalid, _qr),
        throwsA(isA<AimeLoginException>()),
      );
      expect(calls, 0);
    },
  );
}
