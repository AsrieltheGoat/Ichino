import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ichino/models/query_song.dart';
import 'package:ichino/screens/data_query_page.dart';
import 'package:ichino/services/song_alias_service.dart';
import 'package:ichino/services/song_query_service.dart';
import 'package:ichino/state/app_controller.dart';
import 'package:ichino/theme/ichino_theme.dart';

const _catalog = {
  'songs': [
    {
      'id': 30,
      'title': 'ネコ日和。',
      'artist': '猫大樹',
      'difficulties': {
        'standard': [
          {'difficulty': 3, 'level': '12+', 'level_value': 12.6},
        ],
        'dx': [
          {'difficulty': 3, 'level': '13+', 'level_value': 13.7},
          {'difficulty': 4, 'level': '14', 'level_value': 14},
        ],
      },
    },
    {
      'id': 100018,
      'title': '[協]Love You',
      'difficulties': {
        'utage': [
          {'difficulty': 0, 'level': '12?', 'level_value': 0},
        ],
      },
    },
  ],
};

const _statistics = {
  'charts': {
    '30': [
      {},
      {},
      {},
      {'diff': '12+', 'fit_diff': 12.963},
    ],
    '10030': [
      {},
      {},
      {},
      {'diff': '13+', 'fit_diff': 13.457},
      {'diff': '13+', 'fit_diff': 13.9},
    ],
    '100018': [
      {'diff': '12?', 'fit_diff': 12.31},
    ],
  },
};

class _PendingStats extends SongQueryService {
  final pending = Completer<ChartFits>();

  @override
  late final songs = Future.value(SongQueryService.parseSongs(_catalog));

  @override
  late Future<ChartFits> fits = pending.future;

  @override
  void refresh({bool songs = true, bool fits = true}) {
    expect(songs, isFalse);
    expect(fits, isTrue);
    this.fits = Future.value(SongQueryService.parseFits(_statistics));
  }
}

void main() {
  test(
    'public catalog joins fitted values by chart ID, difficulty and level',
    () async {
      final urls = <Uri>[];
      final service = SongQueryService(
        httpClient: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.headers.containsKey('Authorization'), isFalse);
          urls.add(request.url);
          final data = switch (request.url.toString()) {
            'https://maimai.lxns.net/api/v0/maimai/song/list' => _catalog,
            'https://www.diving-fish.com/api/maimaidxprober/chart_stats' =>
              _statistics,
            _ => fail('Unexpected request ${request.url}'),
          };
          return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
        }),
      );

      final songs = await service.songs;
      final fits = await service.fits;
      expect(songs.first.title, 'ネコ日和。');
      final [standard, dx, remaster] = songs.first.charts;
      expect(standard.fittedConstant(fits), 12.963);
      expect(dx.fittedConstant(fits), 13.457);
      expect(remaster.fittedConstant(fits), isNull);
      expect(songs.last.charts.single.constant, isNull);
      expect(songs.last.charts.single.fittedConstant(fits), 12.31);
      for (final term in ['#10030', '３０', '猫大樹', '12.6', '13.46']) {
        expect(QuerySong.search(songs, term, {}, fits).single.id, 30);
      }
      expect(await service.songs, same(songs));
      expect(await service.fits, same(fits));
      expect(urls, hasLength(2));
      service.refresh(fits: false);
      await service.songs;
      expect(await service.fits, same(fits));
      expect(urls, hasLength(3));
    },
  );

  final styles = ValueVariant(IchinoUiStyle.values.toSet());
  testWidgets('signed-out search works while statistics load, fail and retry', (
    tester,
  ) async {
    final style = styles.currentValue!;
    tester.view.physicalSize = style == IchinoUiStyle.googleEra
        ? const Size(360, 800)
        : const Size(1080, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _PendingStats();
    final aliases = SongAliasService(
      httpClient: MockClient((_) async {
        return http.Response.bytes(
          utf8.encode('{"aliases":[{"song_id":30,"aliases":["猫日和","猫歌"]}]}'),
          200,
        );
      }),
    );
    final controller = AppController(
      songAliasService: aliases,
      songQueryService: service,
    );
    addTearDown(controller.dispose);
    await controller.refreshSongAliases(silent: true);
    expect(controller.isLoggedIn, isFalse);
    await tester.pumpWidget(
      MaterialApp(
        home: IchinoUiStyleScope(
          style: style,
          child: MiuixTheme(
            data: IchinoTheme.miuix(
              brightness: Brightness.light,
              seedColor: IchinoTheme.defaultSeed,
            ),
            child: Scaffold(body: DataQueryPage(controller: controller)),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('[協]Love You'));
    await tester.pump();
    expect(find.text('Utage'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '猫歌');
    await tester.pump();
    expect(find.text('ネコ日和。'), findsWidgets);
    expect(find.text('猫日和, 猫歌'), findsOneWidget);
    expect(find.text('12.6'), findsOneWidget);
    expect(find.text('13.7'), findsOneWidget);
    expect(find.text('14.0'), findsOneWidget);

    service.pending.completeError(const FormatException('unavailable'));
    await tester.pumpAndSettle();
    expect(find.text('Fitted constant failed to load'), findsOneWidget);
    expect(find.text('13.7'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('12.96'), findsOneWidget);
    expect(find.text('13.46'), findsOneWidget);
    expect(find.text('13.90'), findsNothing);
    await tester.enterText(find.byType(TextField), 'no match');
    await tester.pump();
    expect(find.text('No matching songs'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(find.text('2 songs'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: styles);
}
