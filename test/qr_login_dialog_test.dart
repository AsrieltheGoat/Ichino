import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/main.dart';
import 'package:ichino/models/account_preview.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/services/aime_login_client.dart';
import 'package:ichino/services/game_client.dart';
import 'package:ichino/services/song_alias_service.dart';
import 'package:ichino/state/app_controller.dart';
import 'package:ichino/widgets/qr_login_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _qrPayload =
    '0123456789ABCDEF0123456789ABCDEF'
    '0123456789ABCDEF0123456789ABCDEF';
const String _qr =
    'SGWC'
    'MAID'
    '261216203000$_qrPayload';

AppConfig _config() => AppConfig(
  serverBaseUrl: 'http://127.0.0.1:8080/Maimai2Servlet/',
  aesKey: List<String>.filled(32, 'k').join(),
  aesIv: List<String>.filled(16, 'i').join(),
  obfuscateParam: 'E1eB3DfD',
  httpHeaderEncryption: '1.60',
  clientId: 'A63E01C3047',
  regionId: 1,
  placeId: 1007,
);

class _FakeSongAliasService extends SongAliasService {
  @override
  Future<Map<int, List<String>>> fetch() async => <int, List<String>>{};
}

class _FakeAimeClient extends AimeLoginClient {
  @override
  Future<AimeLoginResult> login(
    AppConfig config,
    String qrInput, {
    DateTime? now,
  }) async {
    return const AimeLoginResult(
      success: true,
      errorId: 0,
      userId: 123456789,
      token: 'aime-token',
    );
  }
}

class _FakeGameClient extends GameClient {
  final List<String> calls = <String>[];

  @override
  Future<AccountPreview> getUserPreview(
    AppConfig config, {
    required int userId,
    required String token,
  }) async {
    calls.add('GetUserPreviewApi');
    return const AccountPreview(
      userId: 123456789,
      userName: '测试玩家',
      isLogin: false,
      playerRating: 15000,
    );
  }

  @override
  Future<LoginResult> login(AppConfig config, {int? nowSeconds}) async {
    calls.add('UserLoginApi');
    return const LoginResult(
      returnCode: 1,
      loginId: 88,
      loginDateTime: 1700000000,
      raw: <String, dynamic>{},
    );
  }
}

void main() {
  testWidgets('QR login dialog returns content and Preview checkbox value', (
    tester,
  ) async {
    QrLoginRequest? request;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                request = await showQrLoginDialog(context);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('二维码解析内容'), findsOneWidget);
    expect(find.byType(Checkbox), findsOneWidget);
    expect(find.text('Preview 模式'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '登录'))
          .onPressed,
      isNull,
    );

    await tester.enterText(find.byType(TextField), _qr);
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '登录'))
          .onPressed,
      isNotNull,
    );

    await tester.tap(find.text('Preview 模式'));
    await tester.pump();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);

    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();

    expect(request, isNotNull);
    expect(request!.qrContent, _qr);
    expect(request!.previewMode, isTrue);
  });

  testWidgets(
    'dashboard login opens QR dialog and Preview mode skips UserLoginApi',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final game = _FakeGameClient();
      final aime = _FakeAimeClient();
      late AppController controller;
      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        controller = AppController(
          gameClient: game,
          aimeClient: aime,
          songAliasService: _FakeSongAliasService(),
        );
        await controller.init();
        await controller.updateConfig(_config());
      });

      await tester.pumpWidget(IchinoApp(controller: controller));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 650));

      await tester.tap(find.widgetWithText(FilledButton, '登录'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('二维码解析内容'), findsOneWidget);
      expect(find.text('Preview 模式'), findsOneWidget);

      await tester.enterText(find.byType(TextField), _qr);
      await tester.pump();
      await tester.tap(find.text('Preview 模式'));
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, '登录'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.isPreviewOnly, isTrue);
      expect(controller.isLoggedIn, isFalse);
      expect(game.calls, <String>['GetUserPreviewApi']);
      expect(find.text('Preview 账号概要'), findsOneWidget);
      expect(find.text('Preview 模式已加载。'), findsOneWidget);
      expect(find.text('退出预览'), findsOneWidget);
      expect(find.text('登录游戏服务器'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, '登录游戏服务器'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.isLoggedIn, isTrue);
      expect(game.calls, <String>['GetUserPreviewApi', 'UserLoginApi']);
      expect(find.text('Preview 账号概要'), findsNothing);
      expect(find.text('正在同步账号数据，写入冷却中。'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );

  testWidgets('Preview summary fits the mobile dashboard without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final game = _FakeGameClient();
    final aime = _FakeAimeClient();
    late AppController controller;
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      controller = AppController(
        gameClient: game,
        aimeClient: aime,
        songAliasService: _FakeSongAliasService(),
      );
      await controller.init();
      await controller.updateConfig(_config());
      expect(await controller.loginWithQr(_qr, previewMode: true), isTrue);
    });

    await tester.pumpWidget(IchinoApp(controller: controller));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));

    expect(find.text('Preview 账号概要'), findsOneWidget);
    expect(find.text('Preview 模式已加载。'), findsOneWidget);
    expect(find.text('退出预览'), findsOneWidget);
    expect(find.text('登录游戏服务器'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
