import 'package:flutter_test/flutter_test.dart';
import 'package:obsidian_audio/core/utils/m3u_codec.dart';
import 'package:obsidian_audio/models/track.dart';

Track _sampleTrack(int id, String title, String path) => Track(
      id: id,
      title: title,
      artist: 'Artist $id',
      albumArtist: 'Artist $id',
      album: 'Album $id',
      albumId: id,
      artistId: id,
      genre: 'Electronic',
      durationMs: 185000,
      sizeBytes: 4200000,
      filePath: path,
      folderPath: path.substring(0, path.lastIndexOf('/')),
      contentUri: 'content://media/external/audio/media/$id',
      mimeType: 'audio/flac',
      year: 2025,
      trackNumber: id,
      discNumber: 1,
      dateAdded: 1700000000 + id,
      dateModified: 1700000000 + id,
      composer: '',
      bitrateKbps: 920,
      displayName: path.split('/').last,
    );

void main() {
  test('M3uCodec encodes, parses, and matches local tracks by full path and basename', () {
    final t1 = _sampleTrack(1, 'Midnight Echo', '/storage/emulated/0/Music/midnight.flac');
    final t2 = _sampleTrack(2, 'Sub Bass', '/storage/emulated/0/Music/Albums/sub_bass.mp3');

    final encoded = M3uCodec.encode(playlistName: 'Night Mix', tracks: [t1, t2]);
    expect(encoded, contains('#EXTM3U'));
    expect(encoded, contains('#PLAYLIST:Night Mix'));
    expect(encoded, contains('#EXTINF:185,Artist 1 - Midnight Echo'));

    final parsed = M3uCodec.parse('''
#EXTM3U
#PLAYLIST:Imported Mix
#EXTINF:185,A - B
/storage/emulated/0/Music/midnight.flac
#EXTINF:185,C - D
D:\\OtherPC\\sub_bass.mp3
/nonexistent/ghost.mp3
''');
    expect(parsed.name, 'Imported Mix');
    expect(parsed.entries.length, 3);

    final matched = M3uCodec.matchTracks(parsed.entries, [t1, t2]);
    expect(matched.map((t) => t.id).toList(), [1, 2]);
  });
}
