import '../utils/format.dart';

typedef ChartFits = Map<(int, int), ({String? level, double value})>;

class SongChart {
  const SongChart({
    required this.songId,
    required this.type,
    required this.difficulty,
    required this.level,
    required this.constant,
  });

  final int songId;
  final String type;
  final int difficulty;
  final String level;
  final double? constant;

  double? fittedConstant(ChartFits fits) {
    final fit = fits[(songId, difficulty)];
    // The sources may update at different times. Skip charts whose levels have changed.
    if (fit == null || (fit.level != null && fit.level != level)) return null;
    return fit.value;
  }
}

class QuerySong {
  QuerySong({
    required this.id,
    required this.title,
    required this.artist,
    required this.genre,
    required this.bpm,
    required this.charts,
  }) : _searchText = toHalfWidth('$title $artist $genre').toLowerCase();

  final int id;
  final String title;
  final String artist;
  final String genre;
  final int? bpm;
  final List<SongChart> charts;
  final String _searchText;

  static List<QuerySong> search(
    List<QuerySong> songs,
    String input,
    Map<int, List<String>> aliases,
    ChartFits fits,
  ) {
    final query = toHalfWidth(input).trim().toLowerCase();
    if (query.isEmpty) return songs;
    final id = int.tryParse(query.startsWith('#') ? query.substring(1) : query);
    final decimal = query.contains('.') && double.tryParse(query) != null;
    final exact = <QuerySong>[];
    final other = <QuerySong>[];
    for (final song in songs) {
      final names = aliases[song.id] ?? const <String>[];
      if (id != null &&
          (id == song.id || song.charts.any((chart) => chart.songId == id))) {
        exact.insert(0, song);
      } else if (song.title.toLowerCase() == query ||
          names.any((name) => name.toLowerCase() == query)) {
        exact.add(song);
      } else if (song._searchText.contains(query) ||
          names.any((name) => name.toLowerCase().contains(query)) ||
          (decimal &&
              song.charts.any(
                (chart) =>
                    chart.constant?.toStringAsFixed(1) == query ||
                    chart.fittedConstant(fits)?.toStringAsFixed(2) == query,
              ))) {
        other.add(song);
      }
    }
    return [...exact, ...other];
  }
}
