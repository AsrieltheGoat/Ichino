import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/services/game_client.dart';
import 'package:ichino/services/ichino_cipher.dart';
import 'package:ichino/services/mai_repository.dart';

Map<String, dynamic> _decodeRequestBody(Uint8List bytes, AppConfig config) {
  final plain = IchinoCipher.aesCbcPkcs7Decrypt(
    Uint8List.fromList(utf8.encode(config.aesKey)),
    Uint8List.fromList(utf8.encode(config.aesIv)),
    bytes,
  );
  final inflated = ZLibDecoder(raw: true)
      .convert(plain.sublist(2, plain.length - 4));
  return jsonDecode(utf8.decode(inflated)) as Map<String, dynamic>;
}

class _RecordingGameClient extends GameClient {
  final List<int> requestedItemKinds = <int>[];

  @override
  Future<Map<String, dynamic>> postJson(
    String api,
    Map<String, dynamic> body,
    AppConfig config, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    if (api == 'GetUserItemApi') {
      final nextIndex = GameClient.asInt(body['nextIndex']);
      if (nextIndex > 0) {
        requestedItemKinds.add(nextIndex ~/ 10000000000);
      }
      return <String, dynamic>{'userItemList': <dynamic>[], 'nextIndex': 0};
    }
    if (api == 'GetUserDataApi') {
      return <String, dynamic>{
        'userData': <String, dynamic>{'userId': 42, 'playerRating': 15000},
      };
    }
    return <String, dynamic>{};
  }
}

void main() {
  test('snapshot sync only requests supported item kinds', () async {
    final game = _RecordingGameClient();
    final repository = MaiRepository(game);

    final snapshot = await repository.fetchSnapshot(
      const AppConfig(userId: 42, accessCode: ''),
    );

    expect(game.requestedItemKinds, <int>[
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      10,
      11,
      12,
      14,
    ]);
    expect(game.requestedItemKinds, isNot(contains(9)));
    expect(game.requestedItemKinds, isNot(contains(13)));
    expect(game.requestedItemKinds, isNot(contains(15)));
    expect(snapshot.warnings, isEmpty);
  });

  test('paid ticket charge packet follows client chargelog shape', () async {
    const config = AppConfig(
      serverBaseUrl: 'http://127.0.0.1:8080/Maimai2Servlet/',
      aesKey: IchinoDefaults.aesKey,
      aesIv: IchinoDefaults.aesIv,
      obfuscateParam: IchinoDefaults.obfuscateParam,
      httpHeaderEncryption: IchinoDefaults.httpHeaderEncryption,
      userId: 134967694,
      accessCode: '',
      clientId: 'A63E01C3047',
      regionId: 1,
      placeId: 1403,
    );
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response.bytes(
        IchinoCipher.encodeGameRequest(<String, dynamic>{
          'returnCode': 1,
        }, config),
        200,
      );
    });
    final repository = MaiRepository(GameClient(httpClient: client));

    final result = await repository.upsertUserChargeLog(
      config,
      ticketId: 2,
      loginDateTime: 1700000000,
      playerRating: 13842,
      playCount: 5,
    );

    expect(result.returnCode, 1);
    expect(result.userCharge['chargeId'], 2);
    expect(result.userCharge['stock'], 1);
    expect(
      captured.url.toString(),
      endsWith(
        IchinoCipher.obfuscate('UpsertUserChargelogApi', config.obfuscateParam),
      ),
    );
    final body = _decodeRequestBody(captured.bodyBytes, config);
    expect(body['userId'], 134967694);
    expect(body['loginDateTime'], 1700000000);
    final charge = body['userCharge'] as Map<String, dynamic>;
    expect(charge['chargeId'], 2);
    expect(charge['stock'], 1);
    expect(charge['purchaseDate'], isA<String>());
    expect(charge['validDate'], isA<String>());
    expect(charge.keys.toSet(), <String>{
      'chargeId',
      'stock',
      'purchaseDate',
      'validDate',
    });
    final log = body['userChargelog'] as Map<String, dynamic>;
    expect(log['chargeId'], 2);
    expect(log['price'], 0);
    expect(log['playCount'], 5);
    expect(log['playerRating'], 13842);
    expect(log['placeId'], 1403);
    expect(log['regionId'], 1);
    expect(log['clientId'], 'A63E01C3047');
    expect(log['purchaseDate'], charge['purchaseDate']);
  });
}
