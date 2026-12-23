import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:http/http.dart' as http;

import '../models/app_config.dart';

class ChimeException implements Exception {
  ChimeException(this.message, {this.details});

  final String message;
  final String? details;

  @override
  String toString() => message;
}

class ChimeLookupResult {
  const ChimeLookupResult({
    required this.userId,
    required this.errorId,
    required this.timestampText,
    required this.key,
    required this.expectedKey,
    required this.verified,
    required this.raw,
  });

  final int userId;
  final int errorId;
  final String timestampText;
  final String key;
  final String expectedKey;
  final bool verified;
  final Map<String, dynamic> raw;
}

class ChimeClient {
  ChimeClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final http.Client _http;

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? -1;
    return -1;
  }

  static String sha256Upper(String input) =>
      crypto.sha256.convert(utf8.encode(input)).toString().toUpperCase();

  static String aliveUrl(String endpoint) {
    final uri = Uri.tryParse(endpoint.trim());
    if (uri == null) return endpoint.trim();
    final segments = uri.pathSegments.toList();
    if (segments.isNotEmpty && segments.last == 'get_data') {
      segments[segments.length - 1] = 'alive_check';
      return uri.replace(pathSegments: segments).toString();
    }
    return uri.toString();
  }

  Future<void> alive(AppConfig config) async {
    final endpoint = config.chimeEndpoint.trim();
    if (!AppConfig.isValidHttpUrl(endpoint)) {
      throw ChimeException('Enter a valid HTTP or HTTPS Chime URL');
    }
    final url = aliveUrl(endpoint);
    late final http.Response response;
    try {
      response = await _http
          .post(
            Uri.parse(url),
            headers: const <String, String>{
              'Content-Type': 'application/json',
              'Accept': '*/*',
            },
            body: '{}',
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw ChimeException('Chime health check timed out');
    } on Object catch (error) {
      throw ChimeException('Chime health check failed: $error');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ChimeException(
        'Chime health check: HTTP ${response.statusCode}',
        details: response.body,
      );
    }
    if (!response.body.toLowerCase().contains('alive')) {
      throw ChimeException('Invalid Chime health check response', details: response.body);
    }
  }

  Future<ChimeLookupResult> lookup(
    AppConfig config, {
    required String qrCode,
    int? timestamp,
  }) async {
    final endpoint = config.chimeEndpoint.trim();
    if (!AppConfig.isValidHttpUrl(endpoint)) {
      throw ChimeException('Enter a valid HTTP or HTTPS Chime URL');
    }
    final ts = timestamp ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    late final http.Response response;
    try {
      response = await _http
          .post(
            Uri.parse(endpoint),
            headers: const <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(<String, dynamic>{
              'qrCode': qrCode,
              'timestamp': ts,
            }),
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw ChimeException('Chime lookup timed out');
    } on Object catch (error) {
      throw ChimeException('Chime lookup failed: $error');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ChimeException(
        'Chime lookup: HTTP ${response.statusCode}',
        details: response.body,
      );
    }
    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on Object catch (error) {
      throw ChimeException('Could not parse Chime response: $error', details: response.body);
    }
    if (decoded is! Map) {
      throw ChimeException('Invalid Chime response format', details: response.body);
    }
    final json = decoded.cast<String, dynamic>();
    final userId = _asInt(json['userID']);
    final errorId = _asInt(json['errorID']);
    final timestampText = json['timestamp'] == null
        ? ts.toString()
        : json['timestamp'].toString();
    final key = (json['key'] ?? '').toString();
    final expected = sha256Upper('$userId$timestampText${config.chimeSalt}');
    return ChimeLookupResult(
      userId: userId,
      errorId: errorId,
      timestampText: timestampText,
      key: key,
      expectedKey: expected,
      verified: config.chimeSalt.isNotEmpty && key.toUpperCase() == expected,
      raw: json,
    );
  }
}
