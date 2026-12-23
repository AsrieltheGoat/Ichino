import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/account_preview.dart';
import '../models/app_config.dart';
import '../models/session.dart';
import 'ichino_cipher.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.api, this.statusCode, this.details});

  final String message;
  final String? api;
  final int? statusCode;
  final String? details;

  @override
  String toString() {
    final parts = <String>[message];
    if (api != null) parts.add('API=$api');
    if (statusCode != null) parts.add('HTTP=$statusCode');
    return parts.join(' · ');
  }
}

class LoginResult {
  const LoginResult({
    required this.returnCode,
    required this.loginId,
    required this.loginDateTime,
    required this.raw,
  });

  final int returnCode;
  final int loginId;
  final int loginDateTime;
  final Map<String, dynamic> raw;
}

class LogoutResult {
  const LogoutResult({
    required this.returnCode,
    required this.token,
    required this.raw,
  });

  final int returnCode;
  final String token;
  final Map<String, dynamic> raw;
}

class CookieJar {
  final Map<String, String> _cookies = <String, String>{};

  Map<String, String> get values => Map<String, String>.unmodifiable(_cookies);

  void replaceAll(Map<String, String> cookies) {
    _cookies
      ..clear()
      ..addAll(cookies);
  }

  void clear() => _cookies.clear();

  String? get header {
    if (_cookies.isEmpty) return null;
    return _cookies.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join('; ');
  }

  void absorb(String? setCookieHeader) {
    if (setCookieHeader == null || setCookieHeader.isEmpty) return;
    final parts = setCookieHeader.split(RegExp(r',(?=\s*[A-Za-z0-9_\-]+=)'));
    for (final part in parts) {
      final pair = part.split(';').first.trim();
      final eq = pair.indexOf('=');
      if (eq <= 0) continue;
      final name = pair.substring(0, eq).trim();
      final value = pair.substring(eq + 1).trim();
      if (name.isEmpty) continue;
      _cookies[name] = value;
    }
  }
}

/// HTTP transport for the maimai DX Chinese title server.
class GameClient {
  GameClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final http.Client _http;
  final CookieJar jar = CookieJar();

  static int asInt(Object? value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static String asString(Object? value, [String fallback = '']) =>
      value == null ? fallback : value.toString();

  Future<Map<String, dynamic>> postJson(
    String api,
    Map<String, dynamic> body,
    AppConfig config, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final endpoint = IchinoCipher.endpointFor(
      config.normalizedServerBaseUrl,
      api,
      config.obfuscateParam,
    );
    // Match the request headers used by Ichino-master and the official client.
    final headers = <String, String>{
      'User-Agent': IchinoCipher.userAgent(
        api,
        config.obfuscateParam,
        config.userId,
        config.clientId,
      ),
      'Content-Type': 'application/json',
      'Mai-Encoding': config.httpHeaderEncryption,
      'Accept-Encoding': '',
      'Charset': 'UTF-8',
      'Content-Encoding': 'deflate',
      'number': '0',
    };
    final cookieHeader = jar.header;
    if (cookieHeader != null) headers['Cookie'] = cookieHeader;

    late final http.Response response;
    try {
      final payload = IchinoCipher.encodeGameRequest(body, config);
      response = await _http
          .post(Uri.parse(endpoint), headers: headers, body: payload)
          .timeout(timeout);
    } on TimeoutException {
      throw ApiException('$api timed out after ${timeout.inSeconds}s', api: api);
    } on ApiException {
      rethrow;
    } on Object catch (error) {
      throw ApiException('$api request failed: $error', api: api);
    }

    final setCookie = response.headers['set-cookie'];
    if (setCookie != null) jar.absorb(setCookie);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      var errorSnippet = '';
      try {
        errorSnippet = IchinoCipher.decodeGameResponseFlexible(
          response.bodyBytes,
          config,
        );
      } on Object {
        errorSnippet = '';
      }
      if (errorSnippet.length > 300) {
        errorSnippet = errorSnippet.substring(0, 300);
      }
      throw ApiException(
        '$api HTTP ${response.statusCode}',
        api: api,
        statusCode: response.statusCode,
        details: errorSnippet.isEmpty ? null : errorSnippet,
      );
    }

    // Check for empty responses explicitly, since jsonDecode('') only reports
    // “Unexpected end of input (at character 1)”.
    if (response.bodyBytes.isEmpty) {
      throw ApiException(
        '$api returned an empty response',
        api: api,
        statusCode: response.statusCode,
      );
    }

    final decodedBody = IchinoCipher.decodeGameResponseFlexible(
      response.bodyBytes,
      config,
    );
    final snippet = decodedBody.length > 300
        ? decodedBody.substring(0, 300)
        : decodedBody;
    Object? parsed;
    try {
      parsed = jsonDecode(decodedBody);
    } on Object catch (error) {
      throw ApiException(
        'Could not parse $api response: $error',
        api: api,
        statusCode: response.statusCode,
        details: snippet,
      );
    }
    if (parsed is Map<String, dynamic>) return parsed;
    if (parsed is Map) {
      return parsed.map((key, value) => MapEntry(key.toString(), value));
    }
    throw ApiException(
      'Invalid $api response format',
      api: api,
      statusCode: response.statusCode,
      details: snippet,
    );
  }

  Future<AccountPreview> getUserPreview(
    AppConfig config, {
    required int userId,
    required String token,
  }) async {
    final json = await postJson('GetUserPreviewApi', <String, dynamic>{
      'userId': userId,
      'segaIdAuthKey': '',
      'token': token,
      'clientId': config.clientId.trim(),
    }, config.copyWith(userId: userId, token: token, accessCode: ''));
    return AccountPreview.fromJson(json);
  }

  Future<LoginResult> login(AppConfig config, {int? nowSeconds}) async {
    final now = nowSeconds ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;

    // Keep isContinue false and genericFlag zero regardless of legacy settings or UI changes.
    final tokenLogin = config.accessCode.trim().isEmpty;
    final body = <String, dynamic>{
      'userId': config.userId,
      'accessCode': tokenLogin ? '' : config.accessCode.trim(),
      'regionId': config.regionId,
      'placeId': config.placeId,
      'clientId': config.clientId.trim(),
      'dateTime': tokenLogin ? now - 600 : now,
      'loginDateTime': now,
      'isContinue': false,
      'genericFlag': 0,
      'token': config.token,
    };
    final json = await postJson(
      'UserLoginApi',
      body,
      config,
      timeout: const Duration(seconds: 60),
    );
    final code = asInt(json['returnCode']);
    if (code != 1) {
      throw ApiException(
        'UserLoginApi returned returnCode=$code',
        api: 'UserLoginApi',
        details: jsonEncode(json),
      );
    }
    return LoginResult(
      returnCode: code,
      loginId: asInt(json['loginId']),
      loginDateTime: asInt(json['loginDateTime'], now),
      raw: json,
    );
  }

  Future<LogoutResult> logout(AppConfig config, UserSession session) async {
    final body = <String, dynamic>{
      'userId': session.userId,
      'accessCode': session.accessCode,
      'regionId': session.regionId,
      'placeId': session.placeId,
      'clientId': session.clientId,
      'loginDateTime': session.loginDateTime,
      'type': 1,
      'token': session.token,
    };
    final json = await postJson('UserLogoutApi', body, config);
    return LogoutResult(
      returnCode: asInt(json['returnCode'], 1),
      token: asString(json['token'], session.token),
      raw: json,
    );
  }
}
