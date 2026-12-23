import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/models/mapping.dart';
import 'package:ichino/services/mapping_repository.dart';
import 'package:ichino/services/opt_mapping_extractor.dart';
import 'package:ichino/services/song_alias_service.dart';
import 'package:ichino/state/app_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopSongAliasService extends SongAliasService {
  @override
  Future<Map<int, List<String>>> fetch() async => <int, List<String>>{};
}

Future<Directory> _createTempDir() async {
  final dir = await Directory.systemTemp.createTemp('ichino_opt_mapping_');
  addTearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });
  return dir;
}

Future<void> _writeXml(
  Directory root,
  String relativePath,
  String content,
) async {
  final file = File(
    '${root.path}${Platform.pathSeparator}'
    '${relativePath.replaceAll('/', Platform.pathSeparator)}',
  );
  await file.parent.create(recursive: true);
  await file.writeAsString(content);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'extracts songs, partners, collections, tickets and types from OPT',
    () async {
      final root = await _createTempDir();
      await _writeXml(
        root,
        'music/music009999/Music.xml',
        '''<?xml version="1.0" encoding="utf-8"?>
<MusicData>
  <name><id>999999</id><str>测试曲目</str></name>
  <artistName><id>1</id><str>测试艺术家</str></artistName>
  <genreName><id>1</id><str>maimai</str></genreName>
  <AddVersion><id>1</id><str>PRiSMPLUS</str></AddVersion>
  <lockType>2</lockType>
  <eventName><id>261001</id><str>测试活动</str></eventName>
  <disable>false</disable>
</MusicData>''',
      );
      await _writeXml(
        root,
        'partner/partner000034/Partner.xml',
        '''<?xml version="1.0" encoding="utf-8"?>
<PartnerData>
  <name><id>34</id><str>リズ</str></name>
  <genre><id>99</id><str>ALL</str></genre>
</PartnerData>''',
      );
      await _writeXml(
        root,
        'title/title559999/Title.xml',
        '''<?xml version="1.0" encoding="utf-8"?>
<TitleData>
  <name><id>559999</id><str>测试称号</str></name>
  <genre><id>10</id><str>実績</str></genre>
</TitleData>''',
      );
      await _writeXml(
        root,
        'icon/icon559999/Icon.xml',
        '''<?xml version="1.0" encoding="utf-8"?>
<IconData>
  <name><id>559999</id><str>测试头像</str></name>
  <genre><id>10</id><str>実績</str></genre>
</IconData>''',
      );
      await _writeXml(
        root,
        'ticket/ticket30099/Ticket.xml',
        '''<?xml version="1.0" encoding="utf-8"?>
<TicketData>
  <name><id>30099</id><str>测试票</str></name>
  <ticketKind><id>2</id><str>Event</str></ticketKind>
  <isMoney>false</isMoney>
  <areaPercent>0</areaPercent>
  <maxCount>5</maxCount>
  <detail>测试票据</detail>
</TicketData>''',
      );
      await _writeXml(
        root,
        'collectionType/collectionType99/CollectionType.xml',
        '''<?xml version="1.0" encoding="utf-8"?>
<CollectionTypeData>
  <name><id>99</id><str>测试分类</str></name>
  <genreName>分类名</genreName>
  <genreNameTwoLine>分类</genreNameTwoLine>
</CollectionTypeData>''',
      );
      // Sort files are not entries and should be ignored.
      await _writeXml(root, 'title/TitleSort.xml', '<TitleSort/>');

      final mapping = await OptMappingExtractor.extract(root);

      expect(mapping.songs, hasLength(1));
      final song = mapping.songs.single;
      expect(song.id, 999999);
      expect(song.name, '测试曲目');
      expect(song.artist, '测试艺术家');
      expect(song.genre, 'maimai');
      expect(song.versionName, 'PRiSMPLUS');
      expect(song.lockType, 2);
      expect(song.eventId, 261001);
      expect(song.disable, isFalse);

      final partner = mapping.partners.single;
      expect(partner.id, 34);
      expect(partner.name, 'リズ');
      expect(partner.genre, 'ALL');

      expect(mapping.collectionLabels[2], 'Title');
      expect(mapping.collectionFor(2).single.id, 559999);
      expect(mapping.collectionFor(2).single.name, '测试称号');
      expect(mapping.collectionFor(3).single.name, '测试头像');

      final ticket = mapping.tickets.single;
      expect(ticket.id, 30099);
      expect(ticket.kindName, 'Event');
      expect(ticket.isPaid, isFalse);
      expect(ticket.maxCount, 5);

      final type = mapping.collectionTypes.single;
      expect(type.id, 99);
      expect(type.key, '测试分类');
      expect(type.twoLine, '分类');
      expect(describeOptMapping(mapping), contains('Songs: 1'));
    },
  );

  test('extracts mapping from nested data root directory', () async {
    final root = await _createTempDir();
    await _writeXml(root, 'A061/music/music009998/Music.xml', '''<MusicData>
  <name><id>999998</id><str>嵌套曲目</str></name>
  <artistName><str>艺术家</str></artistName>
  <genreName><str>maimai</str></genreName>
  <lockType>0</lockType>
  <disable>true</disable>
</MusicData>''');
    final mapping = await OptMappingExtractor.extract(root);
    expect(mapping.songs.single.id, 999998);
    expect(mapping.songs.single.disable, isTrue);
  });

  test('merges imported OPT mapping into Ichino Mapping without changing bundled asset', () async {
    final root = await _createTempDir();
    final documents = Directory(
      '${root.path}${Platform.pathSeparator}documents',
    );
    final repository = MappingRepository(
      documentsDirectory: () async => documents,
    );
    final bundled = await repository.loadBundled();
    final originalSongName = bundled.songById(8)?.name;
    final incoming = A000Mapping(
      source: 'OPT',
      collectionTypes: const <CollectionTypeInfo>[
        CollectionTypeInfo(
          id: 0,
          key: 'ImportedExit',
          genreName: '导入出口',
          twoLine: '出口',
        ),
      ],
      collections: <int, List<CollectionItem>>{
        2: const <CollectionItem>[
          CollectionItem(id: 999999, name: '导入称号', genre: '测试', kind: 2),
        ],
      },
      collectionLabels: const <int, String>{2: 'Title'},
      partners: const <PartnerInfo>[],
      tickets: const <TicketInfo>[],
      songs: const <SongInfo>[
        SongInfo(
          id: 8,
          name: '被覆盖的曲名',
          artist: '覆盖艺术家',
          genre: 'maimai',
          versionName: 'OVER',
          lockType: 0,
          eventId: 0,
          disable: false,
        ),
        SongInfo(
          id: 999999,
          name: '新曲目',
          artist: '新艺术家',
          genre: 'maimai',
          versionName: 'NEW',
          lockType: 0,
          eventId: 0,
          disable: false,
        ),
      ],
    );

    await repository.importMapping(incoming);
    final overlayFile = File(
      '${documents.path}${Platform.pathSeparator}'
      '${MappingRepository.overlayFileName}',
    );
    expect(await overlayFile.exists(), isTrue);

    final active = await repository.loadActive();
    expect(active.songs.length, bundled.songs.length + 1);
    expect(active.songById(8)?.name, '被覆盖的曲名');
    expect(active.songById(999999)?.name, '新曲目');
    expect(active.collectionFor(2).length, bundled.collectionFor(2).length + 1);
    expect(active.collectionFor(2).any((item) => item.id == 999999), isTrue);
    expect(active.songById(8)?.name, isNot(originalSongName));
    expect(
      active.collectionTypes.firstWhere((item) => item.id == 0).key,
      'ImportedExit',
    );

    // A fresh repository instance reads the persisted overlay too.
    final reopened = MappingRepository(
      documentsDirectory: () async => documents,
    );
    final activeAgain = await reopened.loadActive();
    expect(activeAgain.songById(999999)?.name, '新曲目');

    final bundledAfter = await repository.loadBundled();
    expect(bundledAfter.songById(999999), isNull);
    expect(bundledAfter.songById(8)?.name, originalSongName);
  });

  test(
    'AppController imports OPT mapping and updates active mapping',
    () async {
      final root = await _createTempDir();
      final documents = Directory(
        '${root.path}${Platform.pathSeparator}documents',
      );
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final controller = AppController(
        mappingRepository: MappingRepository(
          documentsDirectory: () async => documents,
        ),
        songAliasService: _NoopSongAliasService(),
      );
      addTearDown(controller.dispose);
      await controller.init();

      final incoming = A000Mapping(
        source: 'OPT',
        collectionTypes: const <CollectionTypeInfo>[],
        collections: const <int, List<CollectionItem>>{},
        collectionLabels: const <int, String>{},
        partners: const <PartnerInfo>[],
        tickets: const <TicketInfo>[],
        songs: const <SongInfo>[
          SongInfo(
            id: 999997,
            name: '导入曲目',
            artist: '导入艺术家',
            genre: 'maimai',
            versionName: 'IMPORT',
            lockType: 0,
            eventId: 0,
            disable: false,
          ),
        ],
      );

      expect(await controller.importOptMapping(incoming), isTrue);
      expect(controller.mapping?.songById(999997)?.name, '导入曲目');
      expect(controller.logs.first.title, 'Ichino Mapping updated');
    },
  );
}
