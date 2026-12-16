import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/services/ichino_cipher.dart';
import 'package:ichino/services/opt_unpacker.dart';

const AppConfig _config = AppConfig(
  serverBaseUrl: IchinoDefaults.serverBaseUrl,
  aesKey: IchinoDefaults.aesKey,
  aesIv: IchinoDefaults.aesIv,
  obfuscateParam: IchinoDefaults.obfuscateParam,
  httpHeaderEncryption: IchinoDefaults.httpHeaderEncryption,
);
final Uint8List _key = Uint8List.fromList(utf8.encode(_config.aesKey));
final Uint8List _iv = Uint8List.fromList(utf8.encode(_config.aesIv));

Map<String, dynamic> decodeFrame(List<int> bytes) {
  final plain = IchinoCipher.aesCbcPkcs7Decrypt(_key, _iv, bytes);
  final deflated = plain.sublist(2, plain.length - 4);
  final inflated = ZLibDecoder(raw: true).convert(deflated);
  return jsonDecode(utf8.decode(inflated)) as Map<String, dynamic>;
}

Uint8List encryptedReply(Map<String, dynamic> json) =>
    IchinoCipher.encodeGameRequest(json, _config);

void main() {
  test('endpoint obfuscation matches known client hashes', () {
    expect(
      IchinoCipher.obfuscate('UserLoginApi', 'E1eB3DfD'),
      'a47dc6573b1eb1085f3d6a05192dbd68',
    );
    expect(
      IchinoCipher.obfuscate('UserLogoutApi', 'E1eB3DfD'),
      '7aeb50d8b5b57c559db2f72a7f350072',
    );
    expect(
      IchinoCipher.obfuscate('UpsertUserAllApi', 'E1eB3DfD'),
      '8efdb5a2ed2c7521eae9396b62c57c20',
    );
    expect(
      IchinoCipher.endpointFor(
        'http://127.0.0.1:8080/Maimai2Servlet',
        'UserLoginApi',
        'E1eB3DfD',
      ),
      'http://127.0.0.1:8080/Maimai2Servlet/a47dc6573b1eb1085f3d6a05192dbd68',
    );
    expect(
      IchinoCipher.userAgent('UserLoginApi', 'E1eB3DfD', 1234, 'CLIENT'),
      'a47dc6573b1eb1085f3d6a05192dbd68#1234',
    );
    expect(
      IchinoCipher.userAgent('UserLoginApi', 'E1eB3DfD', 0, 'CLIENT'),
      'a47dc6573b1eb1085f3d6a05192dbd68#CLIENT',
    );
  });

  test('adler32 matches standard vector', () {
    expect(IchinoCipher.adler32(utf8.encode('Wikipedia')), 0x11E60398);
  });

  test('game request frame round trips and carries JSON payload', () {
    final payload = <String, dynamic>{
      'userId': 281474976710657,
      'accessCode': '12345678901234567890',
      'nested': <String, dynamic>{'ok': true, 'value': 12},
    };
    final frame = IchinoCipher.encodeGameRequest(payload, _config);
    final decoded = decodeFrame(frame);
    expect(decoded['userId'], 281474976710657);
    expect(decoded['nested'], payload['nested']);
    // Frame begins with the zlib header 78 9c after decryption.
    final plain = IchinoCipher.aesCbcPkcs7Decrypt(_key, _iv, frame);
    expect(plain.sublist(0, 2), <int>[0x78, 0x9C]);
  });

  test('encrypted response body decodes to the original JSON string', () {
    final reply = encryptedReply(<String, dynamic>{
      'returnCode': 1,
      'loginId': 42,
      'token': 'abc',
    });
    final text = IchinoCipher.decodeGameResponse(reply, _config);
    final json = jsonDecode(text) as Map<String, dynamic>;
    expect(json['returnCode'], 1);
    expect(json['loginId'], 42);
    expect(json['token'], 'abc');
  });

  test('flexible decoder falls back to plain JSON', () {
    final plain = utf8.encode('{"returnCode":0}');
    expect(
      IchinoCipher.decodeGameResponseFlexible(plain, _config),
      '{"returnCode":0}',
    );
  });

  test('AES-128 CBC no-padding round trips page data', () {
    final key = Uint8List.fromList(List<int>.generate(16, (i) => i));
    final iv = Uint8List.fromList(List<int>.generate(16, (i) => 15 - i));
    final data = Uint8List.fromList(
      List<int>.generate(4096, (i) => (i * 37) & 0xff),
    );
    final enc = IchinoCipher.aesCbcNoPadding128(key, iv, data, encrypt: true);
    final dec = IchinoCipher.aesCbcNoPadding128(key, iv, enc);
    expect(dec, data);
  });

  test('fscrypt secrets match reference fsdecrypt vectors', () {
    expect(OptSecrets.optionKey.first, 0x5c);
    expect(OptSecrets.optionKey.last, 0x97);
    expect(OptSecrets.exfatHeader.sublist(0, 8), <int>[
      0xeb,
      0x76,
      0x90,
      0x45,
      0x58,
      0x46,
      0x41,
      0x54,
    ]);
    expect(
      File('${Directory.current.path}/assets/data/a000_mapping.json')
          .existsSync(),
      isTrue,
    );
  });
}
