import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../models/app_config.dart';
import 'aimedb_transport.dart';

/// aimedb 扫码登录返回的失败说明。
class AimeLoginException implements Exception {
  AimeLoginException(this.message, {this.details});

  final String message;
  final String? details;

  @override
  String toString() => message;
}

class AimeLoginResult {
  const AimeLoginResult({
    required this.success,
    required this.errorId,
    required this.userId,
    required this.token,
    this.message,
  });

  final bool success;
  final int errorId;
  final int userId;
  final String token;
  final String? message;
}

/// aimedb 扫码登录：二维码解析内容（84 位二维码串或二维码链接）→ userID + token。
///
/// 与 Ichino-master / Astral `api/Chime.py` 保持一致：
///   * 签名 key = SHA-256(完整 Keychip + 本机本地时间 + 签名盐)，大写 hex；
///     拼接里不含 qrCode，也不含 titlekey。
///   * 请求体里的 `qrCode` 是 84 串第 21 位起的 64 位载荷，不是整串。
///   * 请求头不能带 `Content-Type`，带了服务器会直接回 errorID=57。
///   * `chipID` 用完整 Keychip（前 4 位 + `-` + 余下 + placeId），游戏服务器才用 11 位短码。
class AimeLoginClient {
  AimeLoginClient({http.Client? httpClient, Uri? endpoint})
    : _http = _resolveHttpClient(httpClient),
      endpoint = endpoint ?? defaultEndpoint;

  /// 默认交给 [AimedbTransport]（Windows 走 WinHTTP，其它平台补全证书链）。
  /// 但如果测试通过 `http.runWithClient` 注入了 MockClient，则沿用注入的客户端。
  static http.Client? _resolveHttpClient(http.Client? provided) {
    if (provided != null) return provided;
    final client = http.Client();
    if (client is IOClient) {
      client.close();
      return null;
    }
    return client;
  }

  static final Uri defaultEndpoint = Uri.https(
    'ai.sys-allnet.cn',
    '/wc_aime/api/get_data',
  );

  static const String signKey = 'XcW5FW4cPArBXEk4vzKz3CIrMuA5EVVW';
  static const String openGameId = 'MAID';
  static const String titleKey = 'SDGB';
  static const String userAgent = 'WC_AIME_LIB';

  static const String qrPrefix = 'SGWC';
  static const String qrGameId = 'MAID';

  /// SGWC(4) + MAID(4) + 时间戳(12)
  static const int qrHeadLength = 20;
  static const int qrTotalLength = 84;

  final http.Client? _http;
  final Uri endpoint;

  Future<http.Response> _post(
    Uri uri, {
    required Map<String, String> headers,
    required List<int> body,
  }) {
    final client = _http;
    if (client != null) {
      return client.post(uri, headers: headers, body: body);
    }
    return AimedbTransport.post(uri, headers: headers, body: body);
  }

  /// 任意输入 → 标准 84 字符二维码串，格式不符时抛 [FormatException]。
  static String normalizeQr(String input) {
    var qr = input.trim();

    if (qr.startsWith('http://') || qr.startsWith('https://')) {
      final uri = Uri.tryParse(qr);
      final path = uri?.path ?? '';
      final match = RegExp(r'/qrcode/req/([^/]+)\.html').firstMatch(path);
      if (match == null) {
        throw FormatException('这个链接里取不出二维码数据：$qr');
      }
      qr = '$qrPrefix${match.group(1)}';
    }

    if (qr.length != qrTotalLength) {
      throw FormatException('二维码内容长度应为 $qrTotalLength 字符，实际 ${qr.length} 字符');
    }
    if (!qr.startsWith(qrPrefix)) {
      throw const FormatException('二维码内容应当以 "SGWC" 开头');
    }
    if (qr.substring(4, 8) != qrGameId) {
      throw const FormatException('二维码内容里的 GameID 应当是 "MAID"');
    }
    final payload = qr.substring(qrHeadLength);
    if (!RegExp(r'^[0-9A-F]+$').hasMatch(payload)) {
      throw const FormatException('二维码载荷必须是大写十六进制');
    }
    return qr;
  }

  /// 请求体 `qrCode` 字段的值：84 串去掉前 20 位后的 64 位载荷。
  static String extractQrPayload(String input) =>
      normalizeQr(input).substring(qrHeadLength);

  /// 真机报的是机台本地墙上时间，所以这里跟随设备时区。
  static String formatTimestamp(DateTime now) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(now.year % 100)}${two(now.month)}${two(now.day)}'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }

  Future<AimeLoginResult> login(
    AppConfig config,
    String qrInput, {
    DateTime? now,
  }) async {
    final chipId = config.fullKeychipId;
    if (chipId.isEmpty) {
      throw AimeLoginException('clientId 不是有效的 Keychip 短码，无法生成 aimedb 签名');
    }

    final qr = normalizeQr(qrInput);
    final timestamp = formatTimestamp(now ?? DateTime.now());
    final key = crypto.sha256
        .convert(utf8.encode(chipId + timestamp + signKey))
        .toString()
        .toUpperCase();

    final bodyBytes = utf8.encode(
      jsonEncode(<String, dynamic>{
        'chipID': chipId,
        'openGameID': openGameId,
        'key': key,
        'qrCode': qr.substring(qrHeadLength),
        'timestamp': timestamp,
        'titlekey': titleKey,
      }),
    );

    late final http.Response response;
    try {
      // 不设置 Content-Type：aimedb 见到这个头会直接拒绝。
      // 默认走 AimedbTransport：Windows 用 WinHTTP 规避 TLS 指纹拦截。
      response = await _post(
        endpoint,
        headers: const <String, String>{
          'Connection': 'Keep-Alive',
          'User-Agent': userAgent,
        },
        body: bodyBytes,
      ).timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw AimeLoginException('aimedb 登录请求超时');
    } on Object catch (error) {
      throw AimeLoginException('aimedb 登录请求异常：$error');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AimeLoginException(
        'aimedb 登录 HTTP ${response.statusCode}',
        details: response.body,
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on Object catch (error) {
      throw AimeLoginException('aimedb 响应解析失败：$error', details: response.body);
    }
    if (decoded is! Map) {
      throw AimeLoginException('aimedb 响应格式异常', details: response.body);
    }
    final json = decoded.cast<String, dynamic>();
    final errorId = _asInt(json['errorID'], -1);
    final userId = _asInt(json['userID'], -1);
    final token = (json['token'] ?? '').toString();

    if (errorId != 0) {
      return AimeLoginResult(
        success: false,
        errorId: errorId,
        userId: userId,
        token: token,
        message: errorId == 57
            ? '登录被拒（errorID=57）：二维码已失效或已被使用'
            : '登录被拒（errorID=$errorId）',
      );
    }
    if (userId <= 0 || token.isEmpty) {
      return AimeLoginResult(
        success: false,
        errorId: errorId,
        userId: userId,
        token: token,
        message:
            '扫码登录没有拿到 userID/token（userID=$userId，token 长度 ${token.length}）',
      );
    }
    return AimeLoginResult(
      success: true,
      errorId: errorId,
      userId: userId,
      token: token,
    );
  }

  static int _asInt(Object? value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }
}
