import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/services/card_login_client.dart';
import 'package:pointycastle/export.dart' show AESEngine, KeyParameter;

const _key = 'local-test-key!!';
const _code = '01020304050607080910';

Uint8List _crypt(Uint8List input, bool encrypt) {
  final cipher = AESEngine()..init(encrypt, KeyParameter(utf8.encode(_key)));
  final output = Uint8List(input.length);
  for (var i = 0; i < input.length; i += 16) {
    cipher.processBlock(input, i, output, i);
  }
  return output;
}

void main() {
  test('card settings default to blank and survive a settings round trip', () {
    const blank = AppConfig();
    expect(blank.cardEndpoint, isEmpty);
    expect(blank.cardKey, isEmpty);
    final config = blank.copyWith(
      cardEndpoint: 'localhost:1234',
      cardKey: _key,
    );
    for (final json in [config.toJson(), config.toLegacyJson()]) {
      final restored = AppConfig.parseCompatibleText(jsonEncode(json));
      expect(restored.cardEndpoint, config.cardEndpoint);
      expect(restored.cardKey, _key);
    }
  });

  test(
    'invalid card data and missing endpoints fail before connecting',
    () async {
      expect(CardRequest(CardMethod.aime, _code).error, isNotNull);
      expect(
        CardRequest(CardMethod.mifare, _code, serial: 'invalid!').error,
        isNotNull,
      );
      expect(
        CardRequest(CardMethod.banapass, '123', serial: '01020304').error,
        isNotNull,
      );
      await expectLater(
        CardLoginClient().lookup(
          const AppConfig(),
          CardRequest(CardMethod.aime, 'ab' * 88),
        ),
        throwsFormatException,
      );
    },
  );

  for (final method in CardMethod.values) {
    test(
      '${method.name} sends the expected frame and accepts a split reply',
      () async {
        final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(server.close);
        final config = AppConfig(
          cardEndpoint: '127.0.0.1:${server.port}',
          cardKey: _key,
          clientId: 'A63E01C3047',
          placeId: 42,
          powerOnGameId: 'SDGA',
        );
        final reader = method == CardMethod.aime;
        final request = CardRequest(
          method,
          reader ? 'ab' * 88 : _code,
          serial: '0123abcd',
        );
        final accepted = server.first;
        final result = CardLoginClient().lookup(config, request);
        final peer = await accepted;
        addTearDown(peer.destroy);
        final input = BytesBuilder();
        final got = peer.takeWhile((bytes) {
          input.add(bytes);
          return input.length < (reader ? 128 : 48);
        }).drain<void>();
        await got;
        final packet = _crypt(input.toBytes(), false);
        final (command, reply, size) = switch (method) {
          CardMethod.mifare => (4, 6, 48),
          CardMethod.banapass => (15, 16, 304),
          CardMethod.aime => (17, 18, 320),
        };
        expect(packet.take(10), [
          0x3e,
          0xa1,
          0x23,
          0x40,
          command,
          0,
          reader ? 120 : 48,
          0,
          0,
          0,
        ]);
        expect(packet.sublist(10, 14), ascii.encode('SDGA'));
        expect(packet[16], 42);
        expect(packet.sublist(20, 31), ascii.encode(config.clientId));
        const bcd = [1, 2, 3, 4, 5, 6, 7, 8, 9, 0x10];
        if (reader) {
          expect(packet.sublist(32, 120), List.filled(88, 0xab));
        } else {
          expect(packet.sublist(32), [
            ...bcd,
            method == CardMethod.banapass ? 2 : 1,
            0x94,
            1,
            0x23,
            0xab,
            0xcd,
          ]);
        }
        final response = Uint8List(size)
          ..setAll(0, [0x3e, 0xa1, 0x23, 0x40, reply, 0]);
        ByteData.sublistView(response)
          ..setUint16(6, size, Endian.little)
          ..setUint16(8, 1, Endian.little)
          ..setUint32(32, 123456, Endian.little);
        if (reader) response.setAll(44, bcd);
        final encrypted = _crypt(response, true);
        peer.add(encrypted.sublist(0, 23));
        await peer.flush();
        peer.add(encrypted.sublist(23));
        await peer.flush();
        expect(await result, (userId: 123456, accessCode: _code));
      },
    );
  }
}
