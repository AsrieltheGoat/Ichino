import 'package:flutter/material.dart';

import '../models/best50.dart';
import '../utils/format.dart';

const _coverSize = 80.0;
const _cellWidth = 296.0;
const _gap = 14.0;

TextStyle _type(
  double size,
  FontWeight weight,
  Color color, {
  double spacing = 0,
}) => TextStyle(
  fontFamily: 'Outfit',
  fontSize: size,
  fontWeight: weight,
  height: 1.15,
  letterSpacing: spacing,
  color: color,
);

/// 使用同一套卡片在手机上重排，导出时固定为五列、宽 1600 逻辑像素。
class Best50Board extends StatelessWidget {
  const Best50Board({super.key, required this.data, this.columns = 5})
    : assert(columns >= 1 && columns <= 5);

  final Best50 data;
  final int columns;

  static ImageProvider artwork(String type, int id) =>
      ResizeImage.resizeIfNeeded(
        192,
        null,
        NetworkImage('https://assets2.lxns.net/maimai/$type/$id.png'),
      );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final compact = columns < 3;
    final padding = compact ? 16.0 : 32.0;
    final ink = dark ? const Color(0xfff2f5ff) : const Color(0xff182239);
    final muted = dark ? const Color(0xffabb6ce) : const Color(0xff64718b);
    final avatar = compact ? 46.0 : 76.0;

    Widget group(String label, Color accent, List<Best50Score> scores) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: _type(
                  compact ? 24 : 32,
                  FontWeight.w800,
                  accent,
                  spacing: -0.6,
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: ColoredBox(
                  color: accent.withValues(alpha: 0.20),
                  child: const SizedBox(height: 2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (scores.isEmpty)
            Text('No scores yet', style: _type(16, FontWeight.w500, muted))
          else
            Wrap(
              spacing: _gap,
              runSpacing: _gap,
              children: [
                for (final (index, score) in scores.indexed)
                  _ScoreCard(
                    score: score,
                    rank: index + 1,
                    ink: ink,
                    muted: muted,
                    dark: dark,
                  ),
              ],
            ),
        ],
      );
    }

    return MediaQuery.withNoTextScaling(
      child: Container(
        width: columns * _cellWidth + (columns - 1) * _gap + 2 * padding,
        padding: EdgeInsets.all(padding),
        color: dark ? const Color(0xff10141e) : const Color(0xfff1f4fa),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipOval(
                  child: _Artwork(type: 'icon', id: data.iconId, size: avatar),
                ),
                SizedBox(width: compact ? 12 : 20),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      data.userName,
                      maxLines: 1,
                      style: _type(
                        compact ? 25 : 42,
                        FontWeight.w700,
                        ink,
                        spacing: -0.6,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'RATING',
                      style: _type(
                        compact ? 11 : 15,
                        FontWeight.w700,
                        muted,
                        spacing: 2,
                      ),
                    ),
                    Text(
                      '${data.rating}',
                      style: _type(
                        compact ? 30 : 52,
                        FontWeight.w800,
                        ink,
                        spacing: -1.3,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            SizedBox(height: compact ? 24 : 34),
            group(
              'BEST 35',
              dark ? const Color(0xff88b6ff) : const Color(0xff2964ee),
              data.best35,
            ),
            SizedBox(height: compact ? 24 : 32),
            group(
              'BEST 15',
              dark ? const Color(0xffff90b7) : const Color(0xffe13779),
              data.best15,
            ),
          ],
        ),
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.type, required this.id, required this.size});

  final String type;
  final int id;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Icon(
        type == 'icon' ? Icons.person : Icons.music_note_rounded,
        size: size * 0.48,
        color: scheme.onSurfaceVariant,
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: id <= 0
          ? placeholder
          : Image(
              image: Best50Board.artwork(type, id),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              frameBuilder: (_, child, frame, _) =>
                  frame == null ? placeholder : child,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({
    required this.score,
    required this.rank,
    required this.ink,
    required this.muted,
    required this.dark,
  });

  final Best50Score score;
  final int rank;
  final Color ink;
  final Color muted;
  final bool dark;

  static const _levels = [
    ('BAS', Color(0xff148456)),
    ('ADV', Color(0xffa66200)),
    ('EXP', Color(0xffd73956)),
    ('MAS', Color(0xff7844d2)),
    ('Re:M', Color(0xffb547ac)),
  ];

  Widget _chart() {
    final (level, color) = _levels[score.level];
    final accent = dark ? Color.lerp(color, Colors.white, 0.43)! : color;
    final ds = score.constant?.toStringAsFixed(1) ?? '—';
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: dark ? 0.15 : 0.09),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text('$level $ds', style: _type(13, FontWeight.w700, accent)),
        ),
        const SizedBox(width: 7),
        Text(
          score.isDx ? 'DX' : 'SD',
          style: _type(13, FontWeight.w600, muted),
        ),
      ],
    );
  }

  // 固定右栏的名次、评级和 RA，左栏过长时只缩小这一行。
  Widget _line(Widget left, Widget right, {bool shrink = true}) {
    return Row(
      children: [
        Expanded(
          child: shrink
              ? FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: left,
                )
              : left,
        ),
        const SizedBox(width: 6),
        right,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final details = Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _line(
          Text(
            score.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _type(16, FontWeight.w600, ink),
          ),
          Text(twoDigits(rank), style: _type(13, FontWeight.w500, muted)),
          shrink: false,
        ),
        _line(
          Text(
            score.achievement,
            style: _type(24, FontWeight.w700, ink, spacing: -0.45),
          ),
          Text(score.grade, style: _type(15, FontWeight.w800, muted)),
        ),
        _line(
          _chart(),
          Text('RA ${score.ra ?? '—'}', style: _type(14, FontWeight.w600, ink)),
        ),
      ],
    );

    return Container(
      width: _cellWidth,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? const Color(0xff1e2534) : Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: _Artwork(
              type: 'jacket',
              id: score.jacketId,
              size: _coverSize,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SizedBox(height: _coverSize, child: details),
          ),
        ],
      ),
    );
  }
}
