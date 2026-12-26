import '../core/utils/formatters.dart';

class Track {
  final int id;
  final String title;
  final String artist;
  final String albumArtist;
  final String album;
  final int albumId;
  final int artistId;
  final String genre;
  final int durationMs;
  final int sizeBytes;
  final String filePath;
  final String folderPath;
  final String contentUri;
  final String mimeType;
  final int year;
  final int trackNumber;
  final int discNumber;
  final int dateAdded; // epoch seconds from MediaStore
  final int dateModified;
  final String composer;
  final int bitrateKbps;
  final int? sampleRateHz;
  final int? bitsPerSample;
  final String? artworkPath;
  final String displayName;

  // User stats merged from SQLite
  final bool isFavorite;
  final int playCount;
  final int lastPlayedAt; // epoch millis

  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.albumArtist,
    required this.album,
    required this.albumId,
    required this.artistId,
    required this.genre,
    required this.durationMs,
    required this.sizeBytes,
    required this.filePath,
    required this.folderPath,
    required this.contentUri,
    required this.mimeType,
    required this.year,
    required this.trackNumber,
    required this.discNumber,
    required this.dateAdded,
    required this.dateModified,
    required this.composer,
    required this.bitrateKbps,
    this.sampleRateHz,
    this.bitsPerSample,
    this.artworkPath,
    required this.displayName,
    this.isFavorite = false,
    this.playCount = 0,
    this.lastPlayedAt = 0,
  });

  Duration get duration => Duration(milliseconds: durationMs.clamp(0, 864000000));

  String get codec => Formatters.audioCodecFromPathOrMime(filePath, mimeType);

  String get folderName => Formatters.folderDisplayName(folderPath);

  bool get isLossless => const {'FLAC', 'WAV', 'ALAC', 'AIFF', 'APE', 'DSF', 'DFF'}.contains(codec);

  String get qualityBadge {
    final parts = <String>[codec];
    if (bitsPerSample != null && bitsPerSample! >= 24) {
      parts.add('$bitsPerSample-bit');
    }
    if (sampleRateHz != null && sampleRateHz! > 0) {
      parts.add(Formatters.sampleRate(sampleRateHz));
    } else if (bitrateKbps > 0) {
      parts.add('$bitrateKbps kbps');
    }
    return parts.join(' • ');
  }

  String get shortQualityTag {
    if (isLossless) return codec;
    if (bitrateKbps > 0) return '$codec $bitrateKbps';
    return codec;
  }

  Track copyWith({
    int? bitrateKbps,
    int? sampleRateHz,
    int? bitsPerSample,
    String? artworkPath,
    bool clearArtwork = false,
    bool? isFavorite,
    int? playCount,
    int? lastPlayedAt,
    String? genre,
    String? composer,
    int? year,
    int? discNumber,
    String? albumArtist,
  }) {
    return Track(
      id: id,
      title: title,
      artist: artist,
      albumArtist: albumArtist ?? this.albumArtist,
      album: album,
      albumId: albumId,
      artistId: artistId,
      genre: genre ?? this.genre,
      durationMs: durationMs,
      sizeBytes: sizeBytes,
      filePath: filePath,
      folderPath: folderPath,
      contentUri: contentUri,
      mimeType: mimeType,
      year: year ?? this.year,
      trackNumber: trackNumber,
      discNumber: discNumber ?? this.discNumber,
      dateAdded: dateAdded,
      dateModified: dateModified,
      composer: composer ?? this.composer,
      bitrateKbps: bitrateKbps ?? this.bitrateKbps,
      sampleRateHz: sampleRateHz ?? this.sampleRateHz,
      bitsPerSample: bitsPerSample ?? this.bitsPerSample,
      artworkPath: clearArtwork ? null : (artworkPath ?? this.artworkPath),
      displayName: displayName,
      isFavorite: isFavorite ?? this.isFavorite,
      playCount: playCount ?? this.playCount,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
    );
  }

  factory Track.fromMediaStoreMap(Map<dynamic, dynamic> map) {
    return Track(
      id: (map['id'] as num?)?.toInt() ?? 0,
      title: (map['title'] as String?) ?? 'Unknown Title',
      artist: (map['artist'] as String?) ?? 'Unknown Artist',
      albumArtist: (map['albumArtist'] as String?) ?? (map['artist'] as String?) ?? 'Unknown Artist',
      album: (map['album'] as String?) ?? 'Unknown Album',
      albumId: (map['albumId'] as num?)?.toInt() ?? 0,
      artistId: (map['artistId'] as num?)?.toInt() ?? 0,
      genre: (map['genre'] as String?) ?? 'Unknown Genre',
      durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      filePath: (map['filePath'] as String?) ?? '',
      folderPath: (map['folderPath'] as String?) ?? '',
      contentUri: (map['contentUri'] as String?) ?? '',
      mimeType: (map['mimeType'] as String?) ?? '',
      year: (map['year'] as num?)?.toInt() ?? 0,
      trackNumber: (map['trackNumber'] as num?)?.toInt() ?? 0,
      discNumber: (map['discNumber'] as num?)?.toInt() ?? 1,
      dateAdded: (map['dateAdded'] as num?)?.toInt() ?? 0,
      dateModified: (map['dateModified'] as num?)?.toInt() ?? 0,
      composer: (map['composer'] as String?) ?? '',
      bitrateKbps: (map['bitrateKbps'] as num?)?.toInt() ?? 0,
      artworkPath: map['artworkPath'] as String?,
      displayName: (map['displayName'] as String?) ?? '',
    );
  }

  Map<String, Object?> toDbMap() {
    return {
      'id': id,
      'title': title,
      'artist': artist,
      'album_artist': albumArtist,
      'album': album,
      'album_id': albumId,
      'artist_id': artistId,
      'genre': genre,
      'duration_ms': durationMs,
      'size_bytes': sizeBytes,
      'file_path': filePath,
      'folder_path': folderPath,
      'content_uri': contentUri,
      'mime_type': mimeType,
      'year': year,
      'track_number': trackNumber,
      'disc_number': discNumber,
      'date_added': dateAdded,
      'date_modified': dateModified,
      'composer': composer,
      'bitrate_kbps': bitrateKbps,
      'artwork_path': artworkPath,
      'display_name': displayName,
    };
  }

  factory Track.fromDbMap(
    Map<String, Object?> map, {
    bool isFavorite = false,
    int playCount = 0,
    int lastPlayedAt = 0,
  }) {
    return Track(
      id: (map['id'] as int?) ?? 0,
      title: (map['title'] as String?) ?? 'Unknown Title',
      artist: (map['artist'] as String?) ?? 'Unknown Artist',
      albumArtist: (map['album_artist'] as String?) ?? 'Unknown Artist',
      album: (map['album'] as String?) ?? 'Unknown Album',
      albumId: (map['album_id'] as int?) ?? 0,
      artistId: (map['artist_id'] as int?) ?? 0,
      genre: (map['genre'] as String?) ?? 'Unknown Genre',
      durationMs: (map['duration_ms'] as int?) ?? 0,
      sizeBytes: (map['size_bytes'] as int?) ?? 0,
      filePath: (map['file_path'] as String?) ?? '',
      folderPath: (map['folder_path'] as String?) ?? '',
      contentUri: (map['content_uri'] as String?) ?? '',
      mimeType: (map['mime_type'] as String?) ?? '',
      year: (map['year'] as int?) ?? 0,
      trackNumber: (map['track_number'] as int?) ?? 0,
      discNumber: (map['disc_number'] as int?) ?? 1,
      dateAdded: (map['date_added'] as int?) ?? 0,
      dateModified: (map['date_modified'] as int?) ?? 0,
      composer: (map['composer'] as String?) ?? '',
      bitrateKbps: (map['bitrate_kbps'] as int?) ?? 0,
      artworkPath: map['artwork_path'] as String?,
      displayName: (map['display_name'] as String?) ?? '',
      isFavorite: isFavorite,
      playCount: playCount,
      lastPlayedAt: lastPlayedAt,
    );
  }
}
