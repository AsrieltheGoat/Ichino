import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/app_config.dart';
import 'ichino_cipher.dart';

class PowerOnException implements Exception {
  PowerOnException(this.message, {this.details});

  final String message;
  final String? details;

  @override
  String toString() => message;
}

class PowerOnResult {
  const PowerOnResult({
    required this.stat,
    required this.uri,
    required this.host,
    required this.regionId,
    required this.regionName,
    required this.placeId,
    required this.placeName,
    required this.token,
    required this.allnetId,
    required this.raw,
  });

  final int stat;
  final String uri;
  final String host;
  final int regionId;
  final String regionName;
  final int placeId;
  final String placeName;
  final String token;
  final String allnetId;
  final Map<String, String> raw;

  String get address => uri.isNotEmpty ? uri : host;

  String get clientId =>
      (raw['clientId'] ??
              raw['client_id'] ??
              raw['clientid'] ??
              raw['allnet_id'] ??
              '')
          .trim();

  String get regionInfo {
    final parts = <String>[];
    for (final key in <String>[
      'region_name1',
      'region_name2',
      'region_name3',
      'country',
    ]) {
      final value = (raw[key] ?? '').trim();
      if (value.isNotEmpty) parts.add(value);
    }
    return parts.join(' / ');
  }
}

/// PowerOn for the Chinese network: POST an AES-128-CBC encrypted
/// `title_id & title_ver & client_id` block (where `client_id` is the PowerOn
/// KeyChipID, not the verification clientId), then use the response's first
/// 16 bytes as the IV to decrypt and URL-decode the reply.
class PowerOnClient {
  PowerOnClient({http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final http.Client _http;

  static const List<int> powerOnKey = <int>[
    47,
    63,
    106,
    111,
    43,
    34,
    76,
    38,
    92,
    67,
    114,
    57,
    40,
    61,
    107,
    71,
  ];

  static const List<int> powerOnIv = <int>[
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
  ];

  static Map<String, String> parseBody(String body) {
    final map = <String, String>{};
    for (final part in body.trim().split('&')) {
      final index = part.indexOf('=');
      if (index <= 0) continue;
      final key = _unquote(part.substring(0, index));
      final value = _unquote(part.substring(index + 1));
      if (key.isNotEmpty) map[key] = value;
    }
    return map;
  }

  static int _hexValue(int code) {
    if (code >= 0x30 && code <= 0x39) return code - 0x30;
    if (code >= 0x41 && code <= 0x46) return code - 0x41 + 10;
    if (code >= 0x61 && code <= 0x66) return code - 0x61 + 10;
    return -1;
  }

  static List<int> _unquoteBytes(String input) {
    final bytes = <int>[];
    for (var i = 0; i < input.length; i++) {
      final code = input.codeUnitAt(i);
      if (code == 0x25 && i + 2 < input.length) {
        final hi = _hexValue(input.codeUnitAt(i + 1));
        final lo = _hexValue(input.codeUnitAt(i + 2));
        if (hi >= 0 && lo >= 0) {
          bytes.add((hi << 4) | lo);
          i += 2;
          continue;
        }
      }
      if (code <= 0x7f) {
        bytes.add(code);
      } else if (code >= 0xD800 && code <= 0xDBFF && i + 1 < input.length) {
        bytes.addAll(utf8.encode(input.substring(i, i + 2)));
        i++;
      } else {
        bytes.addAll(utf8.encode(String.fromCharCode(code)));
      }
    }
    return bytes;
  }

  /// Match `urllib.parse.unquote(value, "utf-8")` in the reference implementation:
  /// decode percent escapes as UTF-8, replace invalid sequences with U+FFFD and preserve `+`.
  static String _unquote(String raw) {
    if (!raw.contains('%')) return raw;
    return utf8.decode(_unquoteBytes(raw), allowMalformed: true);
  }

  static List<int> _pkcs7Pad(List<int> data) {
    final padding = 16 - (data.length % 16);
    return <int>[...data, ...List<int>.filled(padding, padding)];
  }

  static List<int> _pkcs7Unpad(List<int> data) {
    if (data.isEmpty) return data;
    final pad = data.last;
    if (pad < 1 || pad > 16 || pad > data.length) return data;
    for (var i = data.length - pad; i < data.length; i++) {
      if (data[i] != pad) return data;
    }
    return data.sublist(0, data.length - pad);
  }

  static int _parsePlaceId(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return 1;
    if (RegExp('[a-fA-F]').hasMatch(cleaned)) {
      return int.tryParse(cleaned, radix: 16) ?? 1;
    }
    return int.tryParse(cleaned) ?? int.tryParse(cleaned, radix: 16) ?? 1;
  }

  Future<PowerOnResult> send(AppConfig config) async {
    if (!AppConfig.isValidHttpUrl(config.powerOnUrl)) {
      throw PowerOnException('Enter a valid HTTP or HTTPS PowerOn URL');
    }
    final titleId = config.powerOnGameId.trim().isEmpty
        ? 'SDGB'
        : config.powerOnGameId.trim();
    final rawVersion = config.powerOnVersion.trim();
    final titleVer = rawVersion.isEmpty || rawVersion == '1.60.00'
        ? '1.60'
        : rawVersion;
    final keyChipId = config.powerOnKeyChipId.trim();
    if (keyChipId.isEmpty) {
      throw PowerOnException('PowerOn requires KeyChipID');
    }
    final query = 'title_id=$titleId&title_ver=$titleVer&client_id=$keyChipId';
    // As in PowerOn.py, prefix the content with 16 zero bytes and add a 16-byte zero header.
    final content = <int>[...List<int>.filled(16, 0), ...utf8.encode(query)];
    final block = <int>[...List<int>.filled(16, 0), ...content];
    final encrypted = IchinoCipher.aesCbcNoPadding128(
      Uint8List.fromList(powerOnKey),
      Uint8List.fromList(powerOnIv),
      _pkcs7Pad(block),
      encrypt: true,
    );

    late final http.Response response;
    try {
      response = await _http
          .post(
            Uri.parse(config.powerOnUrl.trim()),
            headers: <String, String>{
              'User-Agent': '$titleId;Windows/Lite',
              'Pragma': 'DFI',
            },
            body: encrypted,
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw PowerOnException('PowerOn request timed out');
    } on Object catch (error) {
      throw PowerOnException('PowerOn request failed: $error');
    }
    // The response is binary ciphertext even if labeled text/html; charset=utf-8.
    // Reading response.body would decode it as UTF-8 and throw FormatException.
    final data = response.bodyBytes;
    final details = utf8.decode(data, allowMalformed: true);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PowerOnException(
        'PowerOn HTTP ${response.statusCode}',
        details: details,
      );
    }
    if (data.length < 32 || data.length % 16 != 0) {
      throw PowerOnException('Invalid PowerOn response length', details: details);
    }
    late String decryptedText;
    try {
      final responseIv = Uint8List.fromList(data.sublist(0, 16));
      final decrypted = IchinoCipher.aesCbcNoPadding128(
        Uint8List.fromList(powerOnKey),
        responseIv,
        data,
      );
      final payload = _pkcs7Unpad(decrypted.sublist(16));
      decryptedText = utf8.decode(payload);
    } on Object catch (error) {
      throw PowerOnException('Could not decrypt PowerOn response: $error');
    }

    final fields = parseBody(decryptedText);
    final stat = int.tryParse(fields['result'] ?? fields['stat'] ?? '') ?? 0;
    if (stat != 1) {
      throw PowerOnException('PowerOn result=$stat', details: decryptedText);
    }
    final uri1 = (fields['uri1'] ?? '').trim();
    final uri2 = (fields['uri2'] ?? '').trim();
    var uri = (fields['uri'] ?? '').trim();
    if (uri.isEmpty && uri1.isNotEmpty) {
      uri = '$uri1$uri2';
      if (!uri.endsWith('/')) uri = '$uri/';
    }
    if (uri.isEmpty) {
      throw PowerOnException('PowerOn response is missing the uri field', details: decryptedText);
    }
    return PowerOnResult(
      stat: stat,
      uri: uri,
      host: (fields['host'] ?? '').trim(),
      regionId: int.tryParse(fields['region0'] ?? '') ?? 1,
      regionName: (fields['region_name0'] ?? '').trim(),
      placeId: _parsePlaceId(fields['place_id'] ?? '1'),
      placeName: (fields['name'] ?? fields['nickname'] ?? '').trim(),
      token: (fields['token'] ?? '').trim(),
      allnetId: (fields['allnet_id'] ?? '').trim(),
      raw: fields,
    );
  }
}
