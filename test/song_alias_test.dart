import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ichino/services/song_alias_service.dart';

void main() {
  test('parses alias list JSON and deduplicates aliases', () {
    final aliases = SongAliasService.parse(<String, dynamic>{
      'aliases': <dynamic>[
        <String, dynamic>{
          'song_id': 8,
          'aliases': <dynamic>['真爱歌', ' 真爱歌 ', '真爱', ''],
        },
        <String, dynamic>{
          'song_id': '9',
          'aliases': <dynamic>['别名 9'],
        },
        <String, dynamic>{'song_id': 10, 'aliases': <dynamic>[]},
      ],
    });
    expect(aliases[8], <String>['真爱歌', '真爱']);
    expect(aliases[9], <String>['别名 9']);
    expect(aliases.containsKey(10), isFalse);
  });

  test('cache round trips through SharedPreferences text', () {
    final source = <int, List<String>>{
      8: <String>['真爱歌', '真爱'],
      22: <String>['阴超市', '马叫'],
    };
    final decoded = SongAliasService.decodeCache(
      SongAliasService.encodeCache(source),
    );
    expect(decoded, source);
  });

  test('fetch reads UTF-8 alias names from the endpoint', () async {
    final client = MockClient((request) async {
      expect(request.url.toString(), SongAliasService.endpoint);
      return http.Response.bytes(
        utf8.encode(
          jsonEncode(<String, dynamic>{
            'aliases': <dynamic>[
              <String, dynamic>{
                'song_id': 8,
                'aliases': <dynamic>['真爱歌', '真爱'],
              },
            ],
          }),
        ),
        200,
      );
    });
    final result = await SongAliasService(httpClient: client).fetch();
    expect(result[8], <String>['真爱歌', '真爱']);
  });
}
