import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/services/ichino_cipher.dart';
import 'package:ichino/services/opt_delivery_client.dart';
import 'package:ichino/services/opt_service.dart';
import 'package:ichino/services/opt_unpacker.dart';
import 'package:ichino/services/poweron_client.dart';
import 'package:ichino/state/app_controller.dart';

const AppConfig _config = AppConfig(
  powerOnUrl: 'https://at.sys-allnet.cn/net/initialize',
  powerOnGameId: 'SDGB',
  powerOnVersion: '1.60',
  powerOnKeyChipId: 'A63E01C2805',
);

Uint8List _buildDliReply(String text) {
  final content = <int>[...List<int>.filled(16, 0), ...utf8.encode(text)];
  final pad = 16 - (content.length % 16);
  final padded = <int>[...content, ...List<int>.filled(pad, pad)];
  return IchinoCipher.aesCbcNoPadding128(
    Uint8List.fromList(PowerOnClient.powerOnKey),
    Uint8List(16),
    Uint8List.fromList(padded),
    encrypt: true,
  );
}

class _FakeDeliveryClient extends OptDeliveryClient {
  @override
  Future<List<Uri>> fetchOptionUrls(
    AppConfig config, {
    void Function(String phase, int current, int? total)? onProgress,
  }) async {
    return <Uri>[Uri.parse('https://cdn.test/SDGB_A031.opt')];
  }
}

class _FakeOptService extends OptService {
  String? lastUrl;

  @override
  Future<OptOperationResult> downloadAndUnpack(
    String url, {
    OptProgressCallback? onProgress,
  }) async {
    lastUrl = url;
    return OptOperationResult(
      savedFile: File('dummy.opt'),
      outputPath: 'dummy',
      header: const OptHeader(
        containerType: 1,
        sequenceNumber: 0,
        useCustomIv: false,
        gameId: 'SDGB',
        optionCode: 'A031',
        blockCount: 1,
        blockSize: 1,
        headerBlockCount: 1,
        dataStart: 0,
        plaintextSize: 0,
        builtAt: '',
      ),
      fileCount: 1,
      directoryCount: 1,
      totalBytes: 1,
      downloadedBytes: 1,
    );
  }
}

void main() {
  test(
    'requestInstruction sends the amdaemon DLI request and decrypts uri',
    () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response.bytes(
          _buildDliReply('result=1&uri=https%3A%2F%2Fdli.test%2Fx.dli'),
          200,
          headers: <String, String>{'content-type': 'text/html; charset=utf-8'},
        );
      });

      final result = await OptDeliveryClient(httpClient: client)
          .requestInstruction(_config);

      expect(result.uri, 'https://dli.test/x.dli');
      expect(captured.method, 'POST');
      expect(
        captured.url.toString(),
        'https://at.sys-allnet.cn/net/delivery/instruction',
      );
      expect(captured.headers['user-agent'], 'SDGB;Windows/Lite');
      expect(captured.headers['pragma'], 'DFI');
      expect(
        captured.body,
        'title_id=SDGB&title_ver=1.60&client_id=A63E01C2805&token=0',
      );
    },
  );

  test('requestInstruction reports a missing DLI result', () async {
    final client = MockClient((request) async {
      return http.Response.bytes(
        _buildDliReply('result=-3&uri=null'),
        200,
        headers: <String, String>{'content-type': 'text/html; charset=utf-8'},
      );
    });
    await expectLater(
      OptDeliveryClient(httpClient: client).requestInstruction(_config),
      throwsA(
        isA<OptDeliveryException>().having(
          (error) => error.message,
          'message',
          contains('result=-3'),
        ),
      ),
    );
  });

  test(
    'fetchOptionUrls follows DLI uri and reads optimage dfl/wfl URLs',
    () async {
      final requested = <String>[];
      final client = MockClient((request) async {
        requested.add(request.url.toString());
        if (request.method == 'POST') {
          return http.Response.bytes(
            _buildDliReply('result=1&uri=https%3A%2F%2Fdli.test%2Fx.dli'),
            200,
          );
        }
        expect(request.url.toString(), 'https://dli.test/x.dli');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'appimage': <String, dynamic>{
              'dfl': <String>['https://cdn.test/app.bin'],
            },
            'optimage': <String, dynamic>{
              'serial': 'A031',
              'dfl': <String>['https://cdn.test/SDGB_A031.opt'],
              'wfl': <String>['https://cdn.test/SDGB_A032.opt'],
            },
          }),
          200,
        );
      });

      final urls = await OptDeliveryClient(httpClient: client)
          .fetchOptionUrls(_config);

      expect(urls.map((uri) => uri.toString()), <String>[
        'https://cdn.test/SDGB_A031.opt',
        'https://cdn.test/SDGB_A032.opt',
      ]);
      expect(requested.length, 2);
    },
  );

  test('parseOptionUrls accepts DLI INI OPTION_IMAGE URL', () {
    final urls = OptDeliveryClient.parseOptionUrls('''
[COMMON]
GAME_ID=SDGB
[OPTION_IMAGE]
URL=https://cdn.test/SDGB_A031_old.opt
DOWNLOAD_ID=xyz
''');
    expect(urls.single.toString(), 'https://cdn.test/SDGB_A031_old.opt');
  });

  test('AppController connects DLI result to OPT download', () async {
    final service = _FakeOptService();
    final controller = AppController(
      optService: service,
      optDeliveryClient: _FakeDeliveryClient(),
    );
    final result = await controller.downloadOptFromDelivery();
    expect(result, isNotNull);
    expect(service.lastUrl, 'https://cdn.test/SDGB_A031.opt');
    expect(controller.logs.first.title, 'OPT extraction complete');
    controller.dispose();
  });
}
