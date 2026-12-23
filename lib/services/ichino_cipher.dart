import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:pointycastle/export.dart';

import '../models/app_config.dart';

/// Byte-level implementation of the Chinese maimai DX client transport.
///
/// Request frame: raw JSON -> raw DEFLATE -> [0x78, 0x9C, deflate, adler32]
/// -> AES-256-CBC/PKCS#7.
/// Response frame: AES-256-CBC/PKCS#7 -> strip 2-byte zlib header and 4-byte
/// adler32 -> raw inflate -> JSON.
class IchinoCipher {
  IchinoCipher._();

  static const int blockSize = 16;

  static String md5Hex(String input) =>
      crypto.md5.convert(utf8.encode(input)).toString();

  static String sha256Hex(String input) =>
      crypto.sha256.convert(utf8.encode(input)).toString();

  static String apiName(String api) => '$api${IchinoDefaults.apiSuffix}';

  static String obfuscate(String api, String obfuscateParam) =>
      md5Hex('${apiName(api)}$obfuscateParam');

  static String endpointFor(String baseUrl, String api, String param) {
    var base = baseUrl.trim();
    if (!base.endsWith('/')) base = '$base/';
    return '$base${obfuscate(api, param)}';
  }

  static String userAgent(
    String api,
    String obfuscateParam,
    int userId,
    String clientId,
  ) {
    final hash = obfuscate(api, obfuscateParam);
    return '$hash#${userId != 0 ? userId : clientId}';
  }

  static int adler32(List<int> data) {
    var a = 1;
    var b = 0;
    for (final byte in data) {
      a = (a + byte) % 65521;
      b = (b + a) % 65521;
    }
    return ((b << 16) + a) & 0xFFFFFFFF;
  }

  static Uint8List _keyBytes(String value, int expected, String label) {
    final bytes = Uint8List.fromList(utf8.encode(value));
    if (bytes.length != expected) {
      throw CipherException(
        '$label must be $expected bytes in UTF-8; got ${bytes.length} bytes',
      );
    }
    return bytes;
  }

  static Uint8List _cbc(
    bool encrypt,
    Uint8List key,
    Uint8List iv,
    Uint8List input,
  ) {
    final cipher = CBCBlockCipher(AESEngine())
      ..init(encrypt, ParametersWithIV(KeyParameter(key), iv));
    final output = Uint8List(input.length);
    for (var offset = 0; offset < input.length; offset += blockSize) {
      cipher.processBlock(input, offset, output, offset);
    }
    return output;
  }

  static Uint8List _padPkcs7(List<int> input) {
    final padding = 16 - (input.length % 16);
    final out = Uint8List(input.length + padding);
    out.setRange(0, input.length, input);
    out.fillRange(input.length, out.length, padding);
    return out;
  }

  static Uint8List _unpadPkcs7(Uint8List data) {
    if (data.isEmpty) return data;
    final pad = data.last;
    if (pad < 1 || pad > 16 || pad > data.length) {
      throw const CipherException('Invalid AES/PKCS7 response padding');
    }
    for (var i = data.length - pad; i < data.length; i++) {
      if (data[i] != pad) {
        throw const CipherException('Invalid AES/PKCS7 response padding');
      }
    }
    return Uint8List.sublistView(data, 0, data.length - pad);
  }

  /// AES-256-CBC + PKCS7, used for the game HTTP body.
  static Uint8List aesCbcPkcs7Encrypt(
    Uint8List key,
    Uint8List iv,
    List<int> input,
  ) {
    return _cbc(true, key, iv, _padPkcs7(input));
  }

  static Uint8List aesCbcPkcs7Decrypt(
    Uint8List key,
    Uint8List iv,
    List<int> input,
  ) {
    if (input.length % blockSize != 0) {
      throw const CipherException('AES ciphertext length must be a multiple of 16');
    }
    return _unpadPkcs7(_cbc(false, key, iv, Uint8List.fromList(input)));
  }

  /// AES-128-CBC without padding, used by the fscrypt image format.
  /// [input] must have a length divisible by 16.
  static Uint8List aesCbcNoPadding128(
    Uint8List key,
    Uint8List iv,
    List<int> input, {
    bool encrypt = false,
  }) {
    if (input.length % blockSize != 0) {
      throw const CipherException('fscrypt page length must be a multiple of 16');
    }
    return _cbc(encrypt, key, iv, Uint8List.fromList(input));
  }

  static Uint8List encodeGameRequest(
    Map<String, dynamic> body,
    AppConfig config,
  ) {
    final key = _keyBytes(config.aesKey, 32, 'AES Key');
    final iv = _keyBytes(config.aesIv, 16, 'AES IV');
    final jsonBytes = Uint8List.fromList(utf8.encode(jsonEncode(body)));
    final deflated = ZLibEncoder(raw: true, level: 6).convert(jsonBytes);
    final frame = BytesBuilder(copy: false)
      ..add(const [0x78, 0x9C])
      ..add(deflated)
      ..add([
        (adler32(jsonBytes) >> 24) & 0xFF,
        (adler32(jsonBytes) >> 16) & 0xFF,
        (adler32(jsonBytes) >> 8) & 0xFF,
        adler32(jsonBytes) & 0xFF,
      ]);
    return aesCbcPkcs7Encrypt(key, iv, frame.toBytes());
  }

  static String decodeGameResponse(List<int> cipherBytes, AppConfig config) {
    final key = _keyBytes(config.aesKey, 32, 'AES Key');
    final iv = _keyBytes(config.aesIv, 16, 'AES IV');
    final plain = aesCbcPkcs7Decrypt(key, iv, cipherBytes);
    if (plain.length < 6) {
      throw const CipherException('Response frame too short');
    }
    final framed = plain.sublist(2, plain.length - 4);
    final inflated = ZLibDecoder(raw: true).convert(framed);
    return utf8.decode(inflated);
  }

  /// Tries the official encrypted frame first, then falls back to plain UTF-8
  /// JSON so a misconfigured endpoint still produces a useful error/log.
  static String decodeGameResponseFlexible(List<int> bytes, AppConfig config) {
    try {
      return decodeGameResponse(bytes, config);
    } on Object {
      return utf8.decode(bytes, allowMalformed: true);
    }
  }
}

class CipherException implements Exception {
  const CipherException(this.message);
  final String message;
  @override
  String toString() => message;
}
