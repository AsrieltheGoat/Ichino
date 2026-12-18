import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/models/mapping.dart';
import 'package:ichino/widgets/song_picker.dart';

SongInfo _song(int id, String name, {String versionName = 'BUDDiES'}) {
  return SongInfo(
    id: id,
    name: name,
    artist: 'artist',
    genre: 'maimai',
    versionName: versionName,
    lockType: 0,
    eventId: 1,
    disable: false,
  );
}

void main() {
  test('SongPickerMatcher filters current-version CiRCLE songs', () {
    final songs = <SongInfo>[
      _song(1, 'Old', versionName: 'BUDDiES'),
      _song(2, 'New A', versionName: 'CiRCLE'),
      _song(3, 'New B', versionName: 'circle'),
    ];
    final matched = SongPickerMatcher.filter(
      songs: songs,
      query: '',
      filter: SongListFilter.currentVersion,
      selected: <int>{},
      aliases: const <int, List<String>>{},
    );
    expect(matched.map((song) => song.id), <int>[2, 3]);
  });

  test('SongPickerMatcher query includes song aliases', () {
    final songs = <SongInfo>[_song(8, 'True Love Song')];
    final matched = SongPickerMatcher.filter(
      songs: songs,
      query: '别名真爱',
      filter: SongListFilter.all,
      selected: <int>{},
      aliases: <int, List<String>>{
        8: <String>['别名真爱'],
      },
    );
    expect(matched.single.id, 8);
  });
}
