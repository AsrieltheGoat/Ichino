import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/models/app_config.dart';

Map<String, dynamic> legacyConfig() => <String, dynamic>{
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
  'keychipId': 'A63E-01C28055905',
  'aimeUrl': 'http://ai.sys-allnet.cn/wc_aime/api/get_data',
  'aimeSalt': 'legacy-salt',
  'openGameID': 'MAID',
};

void main() {
  test('1.0 config fields map to 2.0 AppConfig', () {
    final config = AppConfig.fromLegacyJson(legacyConfig());
    expect(
      config.serverBaseUrl,
      'https://maimai-gm.wahlap.com:42081/Maimai2Servlet',
    );
    expect(config.aesKey, 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa');
    expect(config.aesIv, 'iiiiiiiiiiiiiiii');
    expect(config.obfuscateParam, '8bF76dE9');
    expect(config.httpHeaderEncryption, '1.55');
    expect(config.clientId, 'A63E01C2805');
    expect(config.regionId, 1);
    expect(config.placeId, 1403);
    expect(config.regionName, '北京');
    expect(config.placeName, '测试店');
    expect(
      config.chimeEndpoint,
      'http://ai.sys-allnet.cn/wc_aime/api/get_data',
    );
    expect(config.chimeSalt, 'legacy-salt');
  });

  test('1.0 base64 export text is accepted', () {
    final encoded = base64Encode(utf8.encode(jsonEncode(legacyConfig())));
    final config = AppConfig.parseCompatibleText(encoded);
    expect(config.clientId, 'A63E01C2805');
    expect(config.httpHeaderEncryption, '1.55');
    expect(config.regionName, '北京');
  });

  test('empty legacy clientId falls back to the keychip short value', () {
    final map = legacyConfig()..remove('clientId');
    final config = AppConfig.fromLegacyJson(map);
    expect(config.clientId, 'A63E01C2805');
  });

  test('2.0 config exports a 1.0 base64 payload that re-imports', () {
    const config = AppConfig(
      serverBaseUrl: 'https://example.test/Maimai2Servlet/',
      aesKey: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
      aesIv: 'iiiiiiiiiiiiiiii',
      obfuscateParam: 'PARAM',
      httpHeaderEncryption: '1.60',
      clientId: 'A63E01C2805',
      regionId: 1,
      placeId: 1403,
      regionName: '北京',
      placeName: '测试店',
      chimeEndpoint: 'http://ai.sys-allnet.cn/wc_aime/api/get_data',
      chimeSalt: 'salt',
    );
    final encoded = config.toLegacyBase64();
    final exported =
        jsonDecode(utf8.decode(base64Decode(encoded))) as Map<String, dynamic>;
    expect(exported['titleServerUrl'], config.serverBaseUrl);
    expect(exported['apiVersion'], '1.60');
    expect(exported['keychipId'], 'A63E01C2805');
    expect(exported['aimeUrl'], config.chimeEndpoint);
    expect(exported['aimeSalt'], 'salt');
    expect(exported.containsKey('userId'), isFalse);
    expect(exported.containsKey('accessCode'), isFalse);

    final parsed = AppConfig.parseCompatibleText(encoded);
    expect(parsed.serverBaseUrl, config.serverBaseUrl);
    expect(parsed.httpHeaderEncryption, '1.60');
    expect(parsed.regionName, '北京');
    expect(parsed.chimeSalt, 'salt');
  });
}
