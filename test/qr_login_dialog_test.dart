import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/main.dart';
import 'package:ichino/models/account_preview.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/services/aime_login_client.dart';
import 'package:ichino/services/banapass_pairing.dart';
import 'package:ichino/services/card_login_client.dart';
import 'package:ichino/services/game_client.dart';
import 'package:ichino/services/song_alias_service.dart';
import 'package:ichino/state/app_controller.dart';
import 'package:ichino/widgets/card_login_dialog.dart';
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
  testWidgets('Banapass shortcut requires a matching scan and honors preview', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final pairing = BanapassPairing(await SharedPreferences.getInstance());
    const uid = '0123ABCD';
    const code = '01020304050607080910';
    final config = _config().copyWith(
      userId: 123,
      accessCode: code,
      cardEndpoint: 'localhost:1234',
    );
    const channel = MethodChannel('ichino/nfc');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => uid);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    Future<CardLoginInput?> open() => showCardLoginDialog(
      tester.element(find.byType(Scaffold)),
      CardMethod.banapass,
      config.cardEndpoint,
      config: config,
      pairing: pairing,
    );
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    final first = open();
    await tester.pumpAndSettle();
    await tap('Scan NFC card');
    expect(pairing.exists, isFalse);
    await tester.enterText(find.byType(TextField).first, code);
    await tap('Remember this card');
    await tap('Log in');
    final input = (await first)!;
    expect(input.remember, isTrue);
    expect(pairing.exists, isFalse);
    expect(await pairing.remember(config, input.card), isTrue);
    expect(pairing.match(config, 'ABCD0123'), isNull);
    expect(pairing.match(config.copyWith(userId: 456), uid), isNull);
    expect(pairing.match(config.copyWith(cardEndpoint: 'other:1234'), uid), isNull);
    expect(pairing.match(config.copyWith(serverBaseUrl: 'https://other.test'), uid), isNull);
    final direct = open();
    await tester.pumpAndSettle();
    await tap('Scan to log in');
    expect(find.byType(AlertDialog), findsNothing);
    final login = (await direct)!;
    expect(login.previewMode, isFalse);
    expect(login.card.serial, uid);
    expect(login.card.data, code);
    final second = open();
    await tester.pumpAndSettle();
    await tap('Scan to autofill');
    String field(int index) => tester.widget<EditableText>(
      find.byType(EditableText).at(index),
    ).controller.text;
    expect(field(0), code);
    expect(field(1), uid);
    await tester.enterText(find.byType(TextField).last, 'ABCD0123');
    await tester.pumpAndSettle();
    expect(field(0), isEmpty);
    await tap('Scan to autofill');
    await tap('Log in');
    final filled = (await second)!;
    expect(filled.card.data, code);
    expect(filled.card.serial, uid);
    expect(filled.remember, isFalse);
    final third = open();
    await tester.pumpAndSettle();
    await tap('Preview mode');
    await tap('Scan to preview');
    final saved = (await third)!;
    expect(saved.previewMode, isTrue);
    expect(saved.card.data, code);
    expect(saved.card.serial, uid);
    open();
    await tester.pumpAndSettle();
    await tap('Scan to autofill');
    await tap('Forget card shortcut');
    expect(field(0), isEmpty);
    expect(pairing.match(config, uid), isNull);
    expect(find.text('Scan NFC card'), findsOneWidget);
  });

  testWidgets('Banapass keeps the code only when rescanning the same UID', (
    tester,
  ) async {
    const channel = MethodChannel('ichino/nfc');
    final messenger = tester.binding.defaultBinaryMessenger;
    var reply = '0123ABCD';
    messenger.setMockMethodCallHandler(channel, (_) async => reply);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final result = showCardLoginDialog(
      tester.element(find.byType(Scaffold)),
      CardMethod.banapass,
      'localhost:1234',
    );
    await tester.pumpAndSettle();
    const code = '01020304050607080910';
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, code);
    await tester.enterText(fields.last, '01 23 ab cd');
    await tester.tap(find.text('Scan NFC card'));
    await tester.pumpAndSettle();
    String enteredCode() => tester.widget<EditableText>(
      find.byType(EditableText).first,
    ).controller.text;
    expect(enteredCode(), code);
    expect(find.textContaining('NFC-A detected'), findsOneWidget);
    reply = 'ABCD0123';
    await tester.tap(find.text('Scan NFC card'));
    await tester.pumpAndSettle();
    expect(enteredCode(), isEmpty);
    expect(find.textContaining('Different serial'), findsOneWidget);
    await tester.enterText(fields.first, code);
    await tester.enterText(fields.last, 'AB CD 01 23');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    final input = await result;
    expect(input?.card.serial, reply);
    expect(input?.card.data, code);
    expect(input?.card.method, CardMethod.banapass);
  });

  testWidgets('Android NFC fills a serial and clears it on FeliCa detection', (tester) async {
    const channel = MethodChannel('ichino/nfc');
    final messenger = tester.binding.defaultBinaryMessenger;
    var reply = '0123ABCD';
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'scan');
      return reply;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    showCardLoginDialog(tester.element(find.byType(Scaffold)), CardMethod.banapass, '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan NFC card'));
    await tester.pumpAndSettle();
    expect(find.text(reply), findsOneWidget);
    reply = 'felica';
    await tester.tap(find.text('Scan NFC card'));
    await tester.pumpAndSettle();
    expect(find.text('0123ABCD'), findsNothing);
    expect(find.textContaining('FeliCa detected'), findsOneWidget);
  });

  testWidgets('Aime switches to MIFARE and validates card details', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final result = showCardLoginDialog(
      tester.element(find.byType(Scaffold)), CardMethod.aime, 'localhost:1234',
    );
    await tester.pumpAndSettle();
    expect(find.text('AccountS reader data'), findsOneWidget);
    await tester.tap(find.text('Use MIFARE card'));
    await tester.pumpAndSettle();
    expect(find.text('Aime (MIFARE)'), findsOneWidget);
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a 20-digit access code.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '01020304050607080910');
    await tester.enterText(find.byType(TextField).last, '0123abcd');
    await tester.tap(find.text('Preview mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    final input = await result;
    expect(input?.card.method, CardMethod.mifare);
    expect(input?.previewMode, isTrue);
  });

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
    expect(find.text('QR code data'), findsOneWidget);
    expect(find.byType(Checkbox), findsOneWidget);
    expect(find.text('Preview mode'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Log in'))
          .onPressed,
      isNull,
    );

    await tester.enterText(find.byType(TextField), _qr);
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Log in'))
          .onPressed,
      isNotNull,
    );

    await tester.tap(find.text('Preview mode'));
    await tester.pump();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);

    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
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

      expect(find.text('Banapass (AccountEx)'), findsOneWidget);
      expect(find.text('Aime (AccountS)'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('QR code data'), findsOneWidget);
      expect(find.text('Preview mode'), findsOneWidget);

      await tester.enterText(find.byType(TextField), _qr);
      await tester.pump();
      await tester.tap(find.text('Preview mode'));
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Log in'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.isPreviewOnly, isTrue);
      expect(controller.isLoggedIn, isFalse);
      expect(game.calls, <String>['GetUserPreviewApi']);
      expect(find.text('Account preview'), findsOneWidget);
      expect(find.text('Preview loaded.'), findsOneWidget);
      expect(find.text('Exit preview'), findsOneWidget);
      expect(find.text('Log in to game server'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Log in to game server'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.isLoggedIn, isTrue);
      expect(game.calls, <String>['GetUserPreviewApi', 'UserLoginApi']);
      expect(find.text('Account preview'), findsNothing);
      expect(find.text('Syncing account data. Write cooldown active.'), findsOneWidget);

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

    expect(find.text('Account preview'), findsOneWidget);
    expect(find.text('Preview loaded.'), findsOneWidget);
    expect(find.text('Exit preview'), findsOneWidget);
    expect(find.text('Log in to game server'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
