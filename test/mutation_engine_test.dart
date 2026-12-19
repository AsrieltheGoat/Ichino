import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/models/account_snapshot.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/models/mutation_engine.dart';

Map<String, dynamic> baseUserAll() => <String, dynamic>{
  'userData': <dynamic>[
    <String, dynamic>{
      'userName': 'Tester',
      'playerRating': 15000,
      'highestRating': 16000,
      'point': 10,
      'totalPoint': 20,
      'playCount': 5,
    },
  ],
  'userRatingList': <dynamic>[
    <String, dynamic>{
      'rating': 15000,
      'ratingList': <dynamic>[],
      'newRatingList': <dynamic>[],
      'nextRatingList': <dynamic>[],
      'nextNewRatingList': <dynamic>[],
      'udemae': <String, dynamic>{},
    },
  ],
  'userItemList': <dynamic>[],
  'userMusicDetailList': <dynamic>[
    <String, dynamic>{
      'musicId': 11911,
      'level': 3,
      'playCount': 7,
      'achievement': 1005000,
      'comboStatus': 4,
      'syncStatus': 0,
      'deluxscoreMax': 2000,
      'scoreRank': 12,
      'extNum1': 1,
    },
  ],
};

void main() {
  test('addItemQuantity creates and accumulates stock', () {
    final userAll = baseUserAll();
    expect(
      MutationEngine.addItemQuantity(
        userAll,
        kind: 2,
        itemId: 100,
        quantity: 3,
      ),
      isEmpty,
    );
    expect(MutationEngine.ensureItemList(userAll).single['stock'], 3);
    expect(
      MutationEngine.addItemQuantity(
        userAll,
        kind: 2,
        itemId: 100,
        quantity: 2,
      ),
      isEmpty,
    );
    expect(MutationEngine.ensureItemList(userAll).single['stock'], 5);
    expect(
      MutationEngine.addItemQuantity(
        userAll,
        kind: 2,
        itemId: 100,
        quantity: 0,
      ),
      isNotEmpty,
    );
    expect(
      MutationEngine.addItemQuantity(
        userAll,
        kind: 2,
        itemId: 100,
        quantity: 1000000001,
      ),
      isNotEmpty,
    );
  });

  test(
    'standard ticket guard only checks paid ticket ids 2/3/5 with stock',
    () {
      final userAll = baseUserAll();
      expect(MutationEngine.hasStandardTickets(userAll), isFalse);
      MutationEngine.addItemQuantity(userAll, kind: 12, itemId: 3, quantity: 2);
      MutationEngine.addItemQuantity(
        userAll,
        kind: 12,
        itemId: 10005,
        quantity: 9,
      );
      expect(MutationEngine.hasStandardTickets(userAll), isTrue);
      final cleared = MutationEngine.destroyStandardTickets(userAll);
      expect(cleared, 1);
      expect(MutationEngine.hasStandardTickets(userAll), isFalse);
      final ticketItems = MutationEngine.ensureItemList(userAll)
          .where((item) => item['itemKind'] == 12)
          .toList();
      final eventTicket = ticketItems.firstWhere(
        (item) => item['itemId'] == 10005,
      );
      expect(eventTicket['stock'], 9);
      expect(ticketItems.firstWhere((item) => item['itemId'] == 3)['stock'], 0);
    },
  );

  test('partner and collection additions use correct item kinds', () {
    final userAll = baseUserAll();
    expect(MutationEngine.addPartner(userAll, 12), isEmpty);
    expect(
      MutationEngine.addCollection(userAll, kind: 2, itemId: 11, quantity: 4),
      isEmpty,
    );
    final items = MutationEngine.ensureItemList(userAll);
    expect(items.firstWhere((i) => i['itemId'] == 12)['itemKind'], 10);
    final title = items.firstWhere((i) => i['itemKind'] == 2);
    expect(title['itemId'], 11);
    expect(title['stock'], 4);
    expect(title['isValid'], isTrue);
    expect(
      MutationEngine.addCollection(userAll, kind: 12, itemId: 1, quantity: 1),
      isNotEmpty,
    );
  });

  test('rating updates playerRating and preview userRating separately', () {
    final userAll = baseUserAll();
    expect(MutationEngine.setRating(userAll, playerRating: 16200), isEmpty);
    expect(MutationEngine.ensureUserData(userAll)['playerRating'], 16200);
    expect(MutationEngine.ensureUserData(userAll)['highestRating'], 16200);
    expect(MutationEngine.ensurePreviewRating(userAll)['rating'], 15000);

    expect(MutationEngine.setRating(userAll, playerRating: 12000), isEmpty);
    expect(MutationEngine.ensureUserData(userAll)['playerRating'], 12000);
    expect(MutationEngine.ensureUserData(userAll)['highestRating'], 16200);

    expect(MutationEngine.setRating(userAll, previewRating: 17321), isEmpty);
    expect(MutationEngine.ensureUserData(userAll)['playerRating'], 12000);
    expect(MutationEngine.ensurePreviewRating(userAll)['rating'], 17321);
    expect(MutationEngine.setRating(userAll), isNotEmpty);
    expect(MutationEngine.setRating(userAll, previewRating: 99999), isEmpty);
    expect(
      MutationEngine.setRating(userAll, previewRating: 100000),
      isNotEmpty,
    );
  });

  test('mileage accepts full signed int32 range and rejects out-of-range', () {
    final userAll = baseUserAll();
    expect(MutationEngine.setMileage(userAll, 2147483647), isEmpty);
    expect(MutationEngine.ensureUserData(userAll)['point'], 2147483647);
    expect(MutationEngine.ensureUserData(userAll)['totalPoint'], 2147483647);
    expect(MutationEngine.setMileage(userAll, -2147483648), isEmpty);
    expect(MutationEngine.ensureUserData(userAll)['point'], -2147483648);
    expect(MutationEngine.setMileage(userAll, 2147483648), isNotEmpty);
    expect(MutationEngine.setMileage(userAll, -2147483649), isNotEmpty);
  });

  test('unlockSongs writes item kinds 5/6/7 for selected songs', () {
    final userAll = baseUserAll();
    expect(
      MutationEngine.unlockSongs(
        userAll,
        <int>[11911, 1234],
        base: true,
        master: true,
        remaster: true,
      ),
      isEmpty,
    );
    final items = MutationEngine.ensureItemList(userAll);
    int count(int kind) => items.where((i) => i['itemKind'] == kind).length;
    expect(count(5), 2);
    expect(count(6), 2);
    expect(count(7), 2);
    expect(items.firstWhere((i) => i['itemKind'] == 5)['stock'], 1);
    expect(
      MutationEngine.unlockSongs(
        userAll,
        <int>[11911],
        base: false,
        master: false,
        remaster: false,
      ),
      isNotEmpty,
    );
    expect(
      MutationEngine.unlockSongs(
        userAll,
        <int>[],
        base: false,
        master: true,
        remaster: false,
      ),
      isNotEmpty,
    );
  });

  test('sendGiftSongs writes ItemKind 4 and fallback Music unlock rows', () {
    final userAll = baseUserAll();
    expect(MutationEngine.giftSongPresentId(11911), 5011911);
    expect(MutationEngine.sendGiftSongs(userAll, <int>[11911, 1234]), isEmpty);
    final items = MutationEngine.ensureItemList(userAll);
    final presents = items.where((item) => item['itemKind'] == 4).toList();
    final unlocks = items.where((item) => item['itemKind'] == 5).toList();
    expect(presents.map((item) => item['itemId']).toSet(), <int>{
      5011911,
      5001234,
    });
    expect(unlocks.map((item) => item['itemId']).toSet(), <int>{11911, 1234});
    expect(items.every((item) => item['stock'] == 1), isTrue);
    expect(items.every((item) => item['isValid'] == true), isTrue);
    expect(MutationEngine.sendGiftSongs(userAll, <int>[]), isNotEmpty);
    expect(MutationEngine.sendGiftSongs(userAll, <int>[1000000]), isNotEmpty);
  });

  test(
    'zeroScore clears only the selected difficulty and keeps play count',
    () {
      final userAll = baseUserAll();
      expect(MutationEngine.zeroScore(userAll, 11911, 4), isNull);
      final deleted = MutationEngine.zeroScore(userAll, 11911, 3);
      expect(deleted, isNotNull);
      expect(deleted!.previousAchievement, 1005000);
      final detail = deleted.detail;
      expect(detail['achievement'], 0);
      expect(detail['deluxscoreMax'], 0);
      expect(detail['comboStatus'], 0);
      expect(detail['syncStatus'], 0);
      expect(detail['scoreRank'], 0);
      expect(detail['extNum1'], 0);
      expect(detail['playCount'], 7);
    },
  );

  test('zero-score playlog carries newBest flags and zero achievement', () {
    final playlog = MutationEngine.buildZeroScorePlaylog(
      config: const AppConfig(userId: 123, placeId: 9, placeName: 'TestPlace'),
      loginId: 555,
      loginDateTime: 1700000000,
      musicId: 11911,
      level: 3,
      playDate: '2026-12-16',
      userPlayDate: '2026-12-16 12:00:00.0',
    );
    expect(playlog['achievement'], 0);
    expect(playlog['deluxscore'], 0);
    expect(playlog['scoreRank'], 0);
    expect(playlog['isAchieveNewRecord'], isTrue);
    expect(playlog['isDeluxscoreNewRecord'], isTrue);
    expect(playlog['isClear'], isFalse);
    expect(playlog['musicId'], 11911);
    expect(playlog['level'], 3);
    expect(playlog['playlogId'], 555);
    expect(playlog['placeId'], 9);
    expect(playlog['placeName'], 'TestPlace');
    expect(playlog['characterId5'], 0);
    expect(playlog['tapCriticalPerfect'], 0);
    expect(playlog['breakMiss'], 0);
    expect(playlog['isPlayTutorial'], isFalse);
    expect(playlog['trialPlayAchievement'], -1);
    expect(playlog.containsKey('isAchieveNewRecord'), isTrue);
  });

  test(
    'owned collection items are detected by kind, id and positive stock',
    () {
      final snapshot = AccountSnapshot(
        userAll: <String, dynamic>{
          'userItemList': <dynamic>[
            <String, dynamic>{'itemKind': 2, 'itemId': 100, 'stock': 1},
            <String, dynamic>{'itemKind': 2, 'itemId': 101, 'stock': 0},
          ],
        },
        warnings: const <String>[],
        refreshedAt: DateTime(2026, 12, 16),
      );
      expect(snapshot.ownsItem(2, 100), isTrue);
      expect(snapshot.ownsItem(2, 101), isFalse);
      expect(snapshot.ownsItem(3, 100), isFalse);
    },
  );

  test('user name converts full-width ASCII to half-width', () {
    final snapshot = AccountSnapshot(
      userAll: <String, dynamic>{
        'userData': <dynamic>[
          <String, dynamic>{'userName': 'ＡＢＣ１２３　！', 'iconId': 123},
        ],
      },
      warnings: const <String>[],
      refreshedAt: DateTime(2026, 12, 16),
    );
    expect(snapshot.userName, 'ABC123 !');
    expect(snapshot.userIconId, 123);
  });
}
