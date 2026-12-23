import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class SongAliasService {
  SongAliasService({http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final http.Client _http;

  static const String endpoint =
      'https://maimai.lxns.net/api/v0/maimai/alias/list';

  static Map<int, List<String>> parse(dynamic decoded) {
    final result = <int, List<String>>{};
    if (decoded is! Map) return result;
    final entries = decoded['aliases'];
    if (entries is! List) return result;
    for (final entry in entries) {
      if (entry is! Map) continue;
      final rawId = entry['song_id'];
      final songId = rawId is int ? rawId : int.tryParse('$rawId');
      final rawAliases = entry['aliases'];
      if (songId == null || rawAliases is! List) continue;
      final aliases = <String>[];
      for (final alias in rawAliases) {
        final value = '$alias'.trim();
        if (value.isNotEmpty && !aliases.contains(value)) {
          aliases.add(value);
        }
      }
      if (aliases.isNotEmpty) result[songId] = aliases;
    }
    return result;
  }

  Future<Map<int, List<String>>> fetch() async {
    late final http.Response response;
    try {
      response = await _http
          .get(Uri.parse(endpoint))
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw TimeoutException('Song alias request timed out');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException('Song aliases: HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    return parse(decoded);
  }

  static String encodeCache(Map<int, List<String>> aliases) =>
      jsonEncode(aliases.map((id, values) => MapEntry('$id', values)));

  static Map<int, List<String>> decodeCache(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return <int, List<String>>{};
    final result = <int, List<String>>{};
    for (final entry in decoded.entries) {
      final id = int.tryParse('${entry.key}');
      final rawAliases = entry.value;
      if (id == null || rawAliases is! List) continue;
      final aliases = <String>[];
      for (final alias in rawAliases) {
        final value = '$alias'.trim();
        if (value.isNotEmpty && !aliases.contains(value)) {
          aliases.add(value);
        }
      }
      if (aliases.isNotEmpty) result[id] = aliases;
    }
    return result;
  }
}
