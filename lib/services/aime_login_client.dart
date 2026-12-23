import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../models/app_config.dart';
import 'aimedb_transport.dart';

/// Failure details from aimedb QR login.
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

/// aimedb QR login: decoded QR data (84 characters or a URL) → userID + token.
///
/// Matches Ichino-master / Astral `api/Chime.py`:
///   * Signing key = SHA-256(full Keychip + local time + signing salt) in uppercase hex.
///     The input excludes qrCode and titlekey.
///   * The request `qrCode` contains the 64-character payload starting at position 21.
///   * Including `Content-Type` causes the server to return errorID=57.
///   * `chipID` is the full Keychip (first four characters + `-` + remainder + placeId). Only the game server uses the short code.
class AimeLoginClient {
  AimeLoginClient({http.Client? httpClient, Uri? endpoint})
    : _http = _resolveHttpClient(httpClient),
      endpoint = endpoint ?? defaultEndpoint;

  /// Defaults to [AimedbTransport] (WinHTTP on Windows, certificate chain completion elsewhere).
  /// Tests can inject a MockClient via `http.runWithClient`.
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

  /// SGWC(4) + MAID(4) + timestamp(12)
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

  /// Normalize input to an 84-character QR string or throw [FormatException].
  static String normalizeQr(String input) {
    var qr = input.trim();

    if (qr.startsWith('http://') || qr.startsWith('https://')) {
      final uri = Uri.tryParse(qr);
      final path = uri?.path ?? '';
      final match = RegExp(r'/qrcode/req/([^/]+)\.html').firstMatch(path);
      if (match == null) {
        throw FormatException('Could not extract QR data from this URL: $qr');
      }
      qr = '$qrPrefix${match.group(1)}';
    }

    if (qr.length != qrTotalLength) {
      throw FormatException('QR data length must be $qrTotalLength characters; got ${qr.length}');
    }
    if (!qr.startsWith(qrPrefix)) {
      throw const FormatException('QR data must start with "SGWC"');
    }
    if (qr.substring(4, 8) != qrGameId) {
      throw const FormatException('QR GameID must be "MAID"');
    }
    final payload = qr.substring(qrHeadLength);
    if (!RegExp(r'^[0-9A-F]+$').hasMatch(payload)) {
      throw const FormatException('QR payload must use uppercase hexadecimal');
    }
    return qr;
  }

  /// The request `qrCode` is the 64-character payload after the first 20 characters.
  static String extractQrPayload(String input) =>
      normalizeQr(input).substring(qrHeadLength);

  /// Cabinets report local time, so use the device time zone.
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
      throw AimeLoginException('Invalid short Keychip code in clientId. Cannot generate the aimedb signature.');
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
      // aimedb rejects requests with a Content-Type header.
      // AimedbTransport defaults to WinHTTP on Windows because of TLS fingerprint filtering.
      response = await _post(
        endpoint,
        headers: const <String, String>{
          'Connection': 'Keep-Alive',
          'User-Agent': userAgent,
        },
        body: bodyBytes,
      ).timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw AimeLoginException('aimedb login timed out');
    } on Object catch (error) {
      throw AimeLoginException('aimedb login request failed: $error');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AimeLoginException(
        'aimedb login: HTTP ${response.statusCode}',
        details: response.body,
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on Object catch (error) {
      throw AimeLoginException('Could not parse aimedb response: $error', details: response.body);
    }
    if (decoded is! Map) {
      throw AimeLoginException('Invalid aimedb response format', details: response.body);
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
            ? 'Login rejected (errorID=57): QR code expired or already used'
            : 'Login rejected (errorID=$errorId)',
      );
    }
    if (userId <= 0 || token.isEmpty) {
      return AimeLoginResult(
        success: false,
        errorId: errorId,
        userId: userId,
        token: token,
        message:
            'QR login returned no userID or token (userID=$userId, token length ${token.length})',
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
