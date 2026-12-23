import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/app_config.dart';
import 'ichino_cipher.dart';
import 'poweron_client.dart';

class OptDeliveryException implements Exception {
  const OptDeliveryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class OptDeliveryInstruction {
  const OptDeliveryInstruction({required this.uri, required this.raw});

  final String uri;
  final Map<String, String> raw;
}

/// Fetch OPT download instructions (DLI) using the amdaemon netdeliver flow.
///
/// 1. POST to `net/delivery/instruction` with the URL-encoded body
///    `title_id=...&title_ver=...&client_id=...&token=...`;
/// 2. The response uses PowerOn AES framing: the first 16 bytes are the IV. Discard the first 16 decrypted bytes.
/// 3. On `result=1&uri=<DLI URL>`, GET the DLI. Its `optimage` contains
///    the `dfl` / `wfl` download lists.
class OptDeliveryClient {
  OptDeliveryClient({http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final http.Client _http;

  static const String _defaultBase = 'https://at.sys-allnet.cn';

  static Uri instructionUri(AppConfig config) {
    final parsed = Uri.tryParse(config.powerOnUrl.trim());
    if (parsed != null && parsed.hasScheme && parsed.host.isNotEmpty) {
      return Uri(
        scheme: parsed.scheme,
        host: parsed.host,
        port: parsed.hasPort ? parsed.port : null,
        path: '/net/delivery/instruction',
      );
    }
    return Uri.parse('$_defaultBase/net/delivery/instruction');
  }

  static String _normalizedVersion(AppConfig config) {
    final raw = config.powerOnVersion.trim();
    if (raw.isEmpty || raw == '1.60.00') return '1.60';
    return raw;
  }

  Future<OptDeliveryInstruction> requestInstruction(AppConfig config) async {
    final titleId = config.powerOnGameId.trim().isEmpty
        ? 'SDGB'
        : config.powerOnGameId.trim();
    final titleVer = _normalizedVersion(config);
    final clientId = config.powerOnKeyChipId.trim().isNotEmpty
        ? config.powerOnKeyChipId.trim()
        : config.clientId.trim();
    if (clientId.isEmpty) {
      throw const OptDeliveryException('KeyChipID is required to fetch download instructions');
    }
    final token = int.tryParse(config.token.trim()) ?? 0;
    final body =
        'title_id=$titleId&title_ver=$titleVer&client_id=$clientId&token=$token';
    late final http.Response response;
    try {
      response = await _http
          .post(
            instructionUri(config),
            headers: <String, String>{
              'User-Agent': '$titleId;Windows/Lite',
              'Pragma': 'DFI',
              'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const OptDeliveryException('Download instruction request timed out');
    } on Object catch (error) {
      throw OptDeliveryException('Download instruction request failed: $error');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw OptDeliveryException('Download instructions: HTTP ${response.statusCode}');
    }
    final text = _decryptResponse(response.bodyBytes);
    final fields = PowerOnClient.parseBody(text);
    final result = int.tryParse(fields['result'] ?? '') ?? 0;
    if (result != 1) {
      throw OptDeliveryException('Could not fetch download instructions: result=$result (none available)');
    }
    final uri = (fields['uri'] ?? '').trim();
    if (uri.isEmpty || uri.toLowerCase() == 'null') {
      throw const OptDeliveryException('Download instructions did not include a DLI URL');
    }
    return OptDeliveryInstruction(uri: uri, raw: fields);
  }

  Future<List<Uri>> fetchOptionUrls(
    AppConfig config, {
    void Function(String phase, int current, int? total)? onProgress,
  }) async {
    onProgress?.call('Fetching download instructions', 0, null);
    final instruction = await requestInstruction(config);
    onProgress?.call('Downloading DLI', 0, null);
    late final http.Response response;
    try {
      response = await _http
          .get(
            Uri.parse(instruction.uri),
            headers: <String, String>{
              'User-Agent':
                  '${config.powerOnGameId.trim().isEmpty ? 'SDGB' : config.powerOnGameId.trim()};Windows/Lite',
            },
          )
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const OptDeliveryException('DLI download timed out');
    } on Object catch (error) {
      throw OptDeliveryException('DLI download failed: $error');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw OptDeliveryException('DLI download: HTTP ${response.statusCode}');
    }
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    onProgress?.call('Parsing DLI', 0, null);
    final urls = parseOptionUrls(text);
    if (urls.isEmpty) {
      throw const OptDeliveryException('No OPT download URL found in DLI');
    }
    return urls;
  }

  static List<Uri> parseOptionUrls(String text) {
    final found = <String>[];
    try {
      final decoded = jsonDecode(text);
      final optionImage = _findValue(decoded, 'optimage');
      _collectUrls(optionImage ?? decoded, found);
    } on Object {
      // DLI may also be INI text (dliOpt.ini). Try the INI parser next.
    }
    if (found.isEmpty) {
      final lines = text.split(RegExp(r'\r?\n'));
      var inOptionSection = false;
      for (final rawLine in lines) {
        final line = rawLine.trim();
        if (line.isEmpty || line.startsWith(';') || line.startsWith('#')) {
          continue;
        }
        if (line.startsWith('[') && line.endsWith(']')) {
          inOptionSection = line
              .substring(1, line.length - 1)
              .toUpperCase()
              .contains('OPTION_IMAGE');
          continue;
        }
        if (!inOptionSection) continue;
        final index = line.indexOf('=');
        if (index <= 0) continue;
        final key = line.substring(0, index).trim().toUpperCase();
        if (!key.contains('URL')) continue;
        final value = line.substring(index + 1).trim();
        if (_isHttpUrl(value)) found.add(value);
      }
    }
    if (found.isEmpty) {
      for (final match in RegExp(r"""https?://[^\s"'<>]+""").allMatches(text)) {
        if (match.group(0)!.toLowerCase().contains('opt')) {
          found.add(match.group(0)!);
        }
      }
    }
    final uris = <Uri>[];
    final seen = <String>{};
    for (final value in found) {
      final uri = Uri.tryParse(value);
      if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
        continue;
      }
      if (seen.add(uri.toString())) uris.add(uri);
    }
    uris.sort((a, b) {
      final aOpt = a.path.toLowerCase().contains('.opt') ? 0 : 1;
      final bOpt = b.path.toLowerCase().contains('.opt') ? 0 : 1;
      return aOpt.compareTo(bOpt);
    });
    return uris;
  }

  static Object? _findValue(Object? node, String key) {
    if (node is Map) {
      for (final entry in node.entries) {
        if (entry.key.toString().toLowerCase() == key.toLowerCase()) {
          return entry.value;
        }
        final child = _findValue(entry.value, key);
        if (child != null) return child;
      }
    } else if (node is List) {
      for (final item in node) {
        final child = _findValue(item, key);
        if (child != null) return child;
      }
    }
    return null;
  }

  static void _collectUrls(Object? node, List<String> out) {
    if (node is String) {
      if (_isHttpUrl(node)) out.add(node);
    } else if (node is List) {
      for (final item in node) {
        _collectUrls(item, out);
      }
    } else if (node is Map) {
      for (final value in node.values) {
        _collectUrls(value, out);
      }
    }
  }

  static bool _isHttpUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  static String _decryptResponse(Uint8List data) {
    if (data.length < 32 || data.length % 16 != 0) {
      throw const OptDeliveryException('Invalid download instruction response length');
    }
    late Uint8List decrypted;
    try {
      decrypted = IchinoCipher.aesCbcNoPadding128(
        Uint8List.fromList(PowerOnClient.powerOnKey),
        Uint8List.fromList(data.sublist(0, 16)),
        data,
      );
    } on Object catch (error) {
      throw OptDeliveryException('Could not decrypt download instructions: $error');
    }
    final payload = _pkcs7Unpad(decrypted.sublist(16));
    try {
      return utf8.decode(payload);
    } on Object catch (error) {
      throw OptDeliveryException('Could not decode download instructions: $error');
    }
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
}
