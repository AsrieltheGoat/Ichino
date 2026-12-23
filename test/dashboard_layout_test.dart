import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/models/account_preview.dart';
import 'package:ichino/models/account_snapshot.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/models/log_entry.dart';
import 'package:ichino/screens/dashboard_page.dart';
import 'package:ichino/state/app_controller.dart';
import 'package:ichino/theme/ichino_theme.dart';

class _SnapshotController extends AppController {
  _SnapshotController() {
    final music = List<Map<String, dynamic>>.generate(
      130,
      (index) => <String, dynamic>{'musicId': index + 1},
    );
    final collections = List<Map<String, dynamic>>.generate(
      75,
      (index) => <String, dynamic>{
        'itemKind': 1,
        'itemId': index + 1,
        'stock': 1,
      },
    );
    final partners = List<Map<String, dynamic>>.generate(
      11,
      (index) => <String, dynamic>{
        'itemKind': 10,
        'itemId': index + 1,
        'stock': 1,
      },
    );
    _snapshot = AccountSnapshot(
      userAll: <String, dynamic>{
        'userData': <String, dynamic>{
          'userName': 'JVMTI',
          'iconId': 0,
          'playerRating': 13842,
          'point': 2147033947,
          'totalPoint': 5562545,
        },
        'userRatingList': <dynamic>[
          <String, dynamic>{'rating': 90721},
        ],
        'userMusicDetailList': music,
        'userItemList': <dynamic>[...collections, ...partners],
      },
      warnings: const <String>[],
      refreshedAt: DateTime(2025, 12, 17, 0, 8, 11),
    );
  }

  final ValueNotifier<DateTime> _testClock = ValueNotifier<DateTime>(
    DateTime(2025, 12, 17, 8, 11),
  );
  late final AccountSnapshot _snapshot;

  @override
  ValueListenable<DateTime> get clock => _testClock;

  @override
  AppConfig get config => const AppConfig(
    serverBaseUrl: 'https://maimai-gm.wahlap.com:42081/Maimai2Servlet/',
    userId: 134967694,
    regionId: 1,
    regionName: '北京',
    placeId: 1403,
    placeName: '插电北京王府井银泰店',
  );

  @override
  AccountSnapshot? get snapshot => _snapshot;

  @override
  bool get isLoggedIn => true;

  @override
  bool get isPreviewOnly => false;

  @override
  AccountPreview? get preview => null;

  @override
  bool get inCooldown => false;

  @override
  Duration get cooldownRemaining => Duration.zero;

  @override
  bool get busyLogin => false;

  @override
  bool get busyLogout => false;

  @override
  bool get busyRefresh => false;

  @override
  bool get busyWrite => false;

  @override
  bool get isBusy => false;

  @override
  bool get ticketBlocked => false;

  @override
  List<LogEntry> get logs => const <LogEntry>[];

  @override
  void dispose() {
    _testClock.dispose();
    super.dispose();
  }
}

void main() {
  testWidgets('dashboard hero does not overflow with long snapshot data', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _SnapshotController();
    addTearDown(controller.dispose);

    for (final size in <Size>[
      const Size(1360, 880),
      const Size(1200, 760),
      const Size(1600, 1000),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(
          theme: IchinoTheme.build(brightness: Brightness.dark),
          home: Scaffold(body: DashboardPage(controller: controller)),
        ),
      );
      await tester.pump();

      expect(find.text('Ready to make changes.'), findsOneWidget);
      expect(find.text('ID 134967694'), findsOneWidget);
      expect(find.text('Snapshot 12-17 00:08:11'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'overflow at $size');
    }
  });
}
