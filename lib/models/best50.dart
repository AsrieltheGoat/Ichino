import 'account_snapshot.dart';
import 'mapping.dart';
import 'query_song.dart';

class Best50 {
  Best50._(this.userName, this.iconId, this.rating, this.best35, this.best15);

  final String userName;
  final int iconId;
  final int rating;
  final List<Best50Score> best35;
  final List<Best50Score> best15;

  bool get isEmpty => best35.isEmpty && best15.isEmpty;

  factory Best50.fromSnapshot(
    AccountSnapshot snapshot,
    List<QuerySong> songs, {
    A000Mapping? mapping,
  }) {
    final catalog = {for (final song in songs) song.id: song};
    final rating = snapshot.userRating;

    // 服务端已排好名次。两组各自截取，不能用下一候补列表填空。
    List<Best50Score> resolve(String key, int limit) {
      final scores = <Best50Score>[];
      for (final item in AccountSnapshot.listOf(rating, key)) {
        final id = int.tryParse('${item['musicId']}');
        final level = int.tryParse('${item['level']}');
        final raw = int.tryParse('${item['achievement']}');
        if (id == null ||
            id <= 0 ||
            level == null ||
            level < 0 ||
            level > 4 ||
            raw == null ||
            raw < 0) {
          continue;
        }
        final song = catalog[id % 10000] ?? catalog[id];
        final chart = song?.charts
            .where((chart) => chart.songId == id && chart.difficulty == level)
            .firstOrNull;
        final constant = chart?.constant;
        final (grade, ra) = _calculate(raw, constant);
        scores.add(
          Best50Score(
            musicId: id,
            title: song?.title ?? mapping?.songById(id)?.name ?? '#$id',
            level: level,
            constant: constant,
            achievement: '${(raw / 10000).toStringAsFixed(4)}%',
            grade: grade,
            ra: ra,
          ),
        );
        if (scores.length == limit) break;
      }
      return scores;
    }

    return Best50._(
      snapshot.userName,
      snapshot.userIconId,
      snapshot.playerRating,
      resolve('ratingList', 35),
      resolve('newRatingList', 15),
    );
  }
}

class Best50Score {
  const Best50Score({
    required this.musicId,
    required this.title,
    required this.level,
    required this.constant,
    required this.achievement,
    required this.grade,
    required this.ra,
  });

  final int musicId;
  final String title;
  final int level;
  final double? constant;
  final String achievement;
  final String grade;
  final int? ra;

  int get jacketId => musicId % 10000;
  bool get isDx => musicId >= 10000;
}

// 原始达成率下限、系数（×10）和评级。部分边界前的最后一档有单独系数。
const _bands = [
  (1005000, 224, 'SSS+'),
  (1004999, 222, 'SSS'),
  (1000000, 216, 'SSS'),
  (999999, 214, 'SS+'),
  (995000, 211, 'SS+'),
  (990000, 208, 'SS'),
  (989999, 206, 'S+'),
  (980000, 203, 'S+'),
  (970000, 200, 'S'),
  (969999, 176, 'AAA'),
  (940000, 168, 'AAA'),
  (900000, 152, 'AA'),
  (800000, 136, 'A'),
  (799999, 128, 'BBB'),
  (750000, 120, 'BBB'),
  (700000, 112, 'BB'),
  (600000, 96, 'B'),
  (500000, 80, 'C'),
  (400000, 64, 'D'),
  (300000, 48, 'D'),
  (200000, 32, 'D'),
  (100000, 16, 'D'),
  (0, 0, 'D'),
];

(String, int?) _calculate(int raw, double? constant) {
  // 只对计分封顶，卡片仍显示完整达成率。缺少谱面定数时不猜分。
  final capped = raw.clamp(0, 1005000);
  final (_, factor, grade) = _bands.firstWhere((band) => capped >= band.$1);
  final ra = constant == null
      ? null
      : (constant * 10).round() * capped * factor ~/ 100000000;
  return (grade, ra);
}
