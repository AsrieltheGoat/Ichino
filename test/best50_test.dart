import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/models/account_snapshot.dart';
import 'package:ichino/models/best50.dart';
import 'package:ichino/models/query_song.dart';
import 'package:ichino/screens/best50_page.dart';
import 'package:ichino/screens/data_query_page.dart';
import 'package:ichino/services/song_query_service.dart';
import 'package:ichino/state/app_controller.dart';
import 'package:ichino/widgets/best50_board.dart';

Map<String, dynamic> entry(int id, int score, [int level = 3]) => {
  'musicId': id,
  'achievement': score,
  'level': level,
};

AccountSnapshot snapshot(List<Object?> old, List<Object?> recent) =>
    AccountSnapshot(
      userAll: {
        'userData': {
          'userName': 'ＤＸ　玩家Ａ１☆',
          'iconId': 11,
          'playerRating': 12416,
        },
        'userRatingList': [
          {
            'rating': 14000,
            'ratingList': old,
            'newRatingList': recent,
            'nextRatingList': [entry(999, 1000000)],
          },
        ],
      },
      warnings: const [],
      refreshedAt: DateTime(2026),
    );

void main() {
  final catalog = SongQueryService.parseSongs({
    'songs': [
      {
        'id': 42,
        'title': 'Test',
        'difficulties': {
          'standard': [
            {'difficulty': 3, 'level_value': 10.0},
          ],
          'dx': [
            {'difficulty': 2, 'level_value': 11.0},
            {'difficulty': 3, 'level_value': 12.7},
          ],
        },
      },
    ],
  });

  test('uses the signed-in profile, chart ID, difficulty and server order', () {
    final data = Best50.fromSnapshot(
      snapshot(
        [entry(42, 990000), entry(10042, 1008024)],
        [entry(10042, 1000000, 2)],
      ),
      catalog,
    );
    expect(data.userName, 'DX 玩家A1☆');
    expect(data.iconId, 11);
    expect(data.rating, 12416);
    final [sd, dx] = data.best35;
    expect(sd.isDx, isFalse);
    expect(dx.isDx, isTrue);
    expect(sd.jacketId, dx.jacketId);
    expect(sd.ra, 205);
    expect(dx.title, 'Test');
    expect(dx.achievement, '100.8024%');
    expect(dx.grade, 'SSS+');
    expect(dx.ra, 285);
    expect(data.best15.single.constant, 11);
    expect(data.best15.single.ra, 237);
  });

  test('skips malformed rows and limits each list independently', () {
    final data = Best50.fromSnapshot(
      snapshot([
        null,
        {},
        entry(0, 0),
        entry(1, -1),
        entry(1, 1000000, 5),
        {'musicId': '42', 'level': '3', 'achievement': '999999'},
        ...List.generate(40, (i) => entry(i + 1, 980000)),
      ], List.generate(20, (i) => entry(200 + i, 1000000))),
      catalog,
    );
    expect(data.best35, hasLength(35));
    expect(data.best35.first.achievement, '99.9999%');
    expect(data.best35.first.grade, 'SS+');
    expect(data.best35.first.ra, 213);
    expect(data.best35.last.musicId, 34);
    expect(data.best15, hasLength(15));
    expect(data.best15.first.title, '#200');
    expect(data.best15.first.ra, isNull);
    expect(data.best15.last.musicId, 214);
  });

  test('missing groups do not borrow from other lists or candidates', () {
    expect(Best50.fromSnapshot(snapshot([], []), catalog).isEmpty, isTrue);
    final partial = Best50.fromSnapshot(snapshot([], [entry(42, 900000)]), []);
    expect(partial.best35, isEmpty);
    expect(partial.best15.single.grade, 'AA');
    expect(partial.best15.single.ra, isNull);
  });

  testWidgets(
    'B50 requires login, preserves search, and drops the board on logout',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = _Account(_Catalog(Future.value(catalog)));
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => DataQueryPage(controller: controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('B50'), findsNothing);
      controller.update(login: false, preview: true);
      await tester.pump();
      expect(find.text('B50'), findsNothing);
      await tester.enterText(find.byType(TextField), 'keep this search');
      controller.update(login: true);
      await tester.pump();
      await tester.tap(find.text('B50'));
      await tester.pumpAndSettle();
      expect(find.text('Refresh to sync account data'), findsOneWidget);
      controller.update(login: true, data: snapshot([], []));
      await tester.pump();
      expect(find.text('No B50 scores yet'), findsOneWidget);
      expect(find.byTooltip('Save B50 image'), findsNothing);
      controller.update(
        login: true,
        data: snapshot([entry(42, 990000)], [entry(10042, 1008024)]),
      );
      await tester.pumpAndSettle();
      expect(find.text('DX 玩家A1☆'), findsOneWidget);
      expect(find.text('12416'), findsOneWidget);
      expect(find.text('RA 285'), findsOneWidget);
      expect(find.text('RA 205'), findsOneWidget);
      expect(find.text('Test'), findsNWidgets(2));
      expect(find.byTooltip('Save B50 image'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('BEST 15')).dy,
        greaterThan(tester.getBottomLeft(find.text('99.0000%')).dy),
      );
      controller.update(login: false);
      await tester.pumpAndSettle();
      expect(find.byType(Best50Board), findsNothing);
      expect(find.text('DX 玩家A1☆'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('keep this search'), findsOneWidget);
      expect(find.text('B50'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'full board adapts to phone and tablet widths even if the catalog fails',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 650);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final pending = Completer<List<QuerySong>>();
      final account = _Account(_Catalog(pending.future));
      addTearDown(account.dispose);
      account.update(
        login: true,
        data: snapshot(
          List.generate(35, (i) => entry(10101 + i, 1005522, 4)),
          List.generate(15, (i) => entry(201 + i, 998001, 2)),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Best50Page(controller: account),
        ),
      );
      pending.completeError(const FormatException('offline'));
      await tester.pumpAndSettle();
      expect(find.text('100.5522%'), findsNWidgets(35));
      expect(find.text('99.8001%'), findsNWidgets(15));
      expect(find.text('RA —'), findsNWidgets(50));
      expect(tester.widget<Best50Board>(find.byType(Best50Board)).columns, 1);
      tester.view.physicalSize = const Size(1360, 880);
      await tester.pumpAndSettle();
      expect(tester.widget<Best50Board>(find.byType(Best50Board)).columns, 5);
      expect(
        tester.getTopLeft(find.text('#10101')).dy,
        tester.getTopLeft(find.text('#10105')).dy,
      );
      expect(
        tester.getTopLeft(find.text('#10106')).dy,
        greaterThan(tester.getTopLeft(find.text('#10105')).dy),
      );
      expect(tester.takeException(), isNull);
    },
  );
}

class _Catalog extends SongQueryService {
  _Catalog(this.songs);
  @override
  final Future<List<QuerySong>> songs;

  @override
  late final Future<ChartFits> fits = Future.value({});
}

class _Account extends AppController {
  _Account(SongQueryService catalog) : super(songQueryService: catalog);

  @override
  bool isLoggedIn = false;
  @override
  bool isPreviewOnly = false;
  @override
  AccountSnapshot? snapshot;

  void update({
    required bool login,
    bool preview = false,
    AccountSnapshot? data,
  }) {
    isLoggedIn = login;
    isPreviewOnly = preview;
    snapshot = data;
    notifyListeners();
  }
}
