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
/// `title_id & title_ver & client_id` block to `net/initialize`, then use the
/// response's first 16 bytes as the IV to decrypt and URL-decode the reply.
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
      final key = Uri.decodeQueryComponent(part.substring(0, index));
      final value = Uri.decodeQueryComponent(part.substring(index + 1));
      map[key] = value;
    }
    return map;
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
      throw PowerOnException('PowerOn 端点需为有效的 http/https 地址');
    }
    final titleId = config.powerOnGameId.trim().isEmpty
        ? 'SDGB'
        : config.powerOnGameId.trim();
    final titleVer = config.powerOnVersion.trim();
    final clientId = config.clientId.trim();
    if (clientId.isEmpty) {
      throw PowerOnException('PowerOn 需要 clientId');
    }
    final query = 'title_id=$titleId&title_ver=$titleVer&client_id=$clientId';
    final content = <int>[...List<int>.filled(16, 0), ...utf8.encode(query)];
    final encrypted = IchinoCipher.aesCbcNoPadding128(
      Uint8List.fromList(powerOnKey),
      Uint8List.fromList(powerOnIv),
      _pkcs7Pad(content),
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
              'Content-Type': 'application/octet-stream',
            },
            body: encrypted,
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw PowerOnException('PowerOn 请求超时');
    } on Object catch (error) {
      throw PowerOnException('PowerOn 请求异常：$error');
    }
    final textResponse = response.body;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PowerOnException(
        'PowerOn HTTP ${response.statusCode}',
        details: textResponse,
      );
    }
    final data = response.bodyBytes;
    if (data.length < 32 || data.length % 16 != 0) {
      throw PowerOnException('PowerOn 响应长度异常', details: textResponse);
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
      decryptedText = utf8.decode(payload, allowMalformed: true);
    } on Object catch (error) {
      throw PowerOnException('PowerOn 响应解密失败：$error');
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
      throw PowerOnException('PowerOn 响应缺少 uri 字段', details: decryptedText);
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
