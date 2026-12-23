import 'dart:convert';
import 'dart:isolate';

import 'package:http/http.dart' as http;

import '../models/query_song.dart';

class SongQueryService {
  SongQueryService({http.Client? httpClient}) : _http = httpClient;

  static final _songList = Uri.parse(
    'https://maimai.lxns.net/api/v0/maimai/song/list',
  );
  static final _chartStats = Uri.parse(
    'https://www.diving-fish.com/api/maimaidxprober/chart_stats',
  );

  final http.Client? _http;
  Future<List<QuerySong>>? _songs;
  Future<ChartFits>? _fits;

  // Reuse library and statistics requests across searches and page changes during this run.
  Future<List<QuerySong>> get songs => _songs ??= _fetch(_songList, parseSongs);
  Future<ChartFits> get fits => _fits ??= _fetch(_chartStats, parseFits);

  void refresh({bool songs = true, bool fits = true}) {
    if (songs) _songs = null;
    if (fits) _fits = null;
  }

  Future<T> _fetch<T>(Uri url, T Function(Object?) parse) async {
    final response = await (_http?.get(url) ?? http.get(url)).timeout(
      const Duration(seconds: 15),
    );
    if (response.statusCode != 200) {
      throw http.ClientException('HTTP ${response.statusCode}', url);
    }
    final bytes = response.bodyBytes;
    return Isolate.run(() => parse(jsonDecode(utf8.decode(bytes))));
  }

  static List<QuerySong> parseSongs(Object? data) {
    final songs = <QuerySong>[];
    if (data case {'songs': final List entries}) {
      for (final entry in entries) {
        if (entry is! Map) continue;
        final id = int.tryParse('${entry['id']}');
        final title = entry['title'];
        if (id == null || title is! String || title.isEmpty) continue;
        songs.add(
          QuerySong(
            id: id,
            title: title,
            artist: entry['artist']?.toString() ?? '',
            genre: entry['genre']?.toString() ?? '',
            bpm: int.tryParse('${entry['bpm']}'),
            charts: _parseCharts(id, entry['difficulties']),
          ),
        );
      }
    }
    if (songs.isEmpty) throw const FormatException('Song library is empty');
    return songs;
  }

  static List<SongChart> _parseCharts(int id, Object? difficulties) {
    final charts = <SongChart>[];
    if (difficulties is! Map) return charts;
    for (final type in ['standard', 'dx', 'utage']) {
      final entries = difficulties[type];
      if (entries is! List) continue;
      // LXNS shares song IDs. Diving-Fish uses cabinet IDs for DX charts. Utage has separate IDs.
      final songId = type == 'dx' && id < 10000 ? id + 10000 : id;
      for (final entry in entries.whereType<Map>()) {
        final difficulty = int.tryParse('${entry['difficulty']}');
        if (difficulty == null || difficulty < 0) continue;
        final value = double.tryParse('${entry['level_value']}');
        charts.add(
          SongChart(
            songId: songId,
            type: type,
            difficulty: difficulty,
            level: entry['level']?.toString() ?? '—',
            constant: value != null && value.isFinite && value > 0
                ? value
                : null,
          ),
        );
      }
    }
    return charts;
  }

  static ChartFits parseFits(Object? data) {
    final ChartFits fits = {};
    if (data case {'charts': final Map charts}) {
      for (final entry in charts.entries) {
        final id = int.tryParse('${entry.key}');
        final values = entry.value;
        if (id == null || values is! List) continue;
        for (final (index, chart) in values.indexed) {
          if (chart is! Map) continue;
          final value = double.tryParse('${chart['fit_diff']}');
          if (value == null || !value.isFinite || value <= 0) continue;
          fits[(id, index)] = (level: chart['diff']?.toString(), value: value);
        }
      }
    }
    if (fits.isEmpty) throw const FormatException('No fitted constants available');
    return fits;
  }
}
