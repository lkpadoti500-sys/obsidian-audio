import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/audio_effects_state.dart';
import '../models/playlist.dart';
import '../models/track.dart';

/// Persistent offline SQLite database for Obsidian Audio.
class DatabaseService {
  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, 'obsidian_audio.db');
    _db = await openDatabase(
      fullPath,
      version: 1,
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE tracks (
            id INTEGER PRIMARY KEY,
            title TEXT NOT NULL,
            artist TEXT NOT NULL,
            album_artist TEXT NOT NULL,
            album TEXT NOT NULL,
            album_id INTEGER NOT NULL,
            artist_id INTEGER NOT NULL,
            genre TEXT NOT NULL,
            duration_ms INTEGER NOT NULL,
            size_bytes INTEGER NOT NULL,
            file_path TEXT NOT NULL,
            folder_path TEXT NOT NULL,
            content_uri TEXT NOT NULL,
            mime_type TEXT NOT NULL,
            year INTEGER NOT NULL,
            track_number INTEGER NOT NULL,
            disc_number INTEGER NOT NULL,
            date_added INTEGER NOT NULL,
            date_modified INTEGER NOT NULL,
            composer TEXT NOT NULL,
            bitrate_kbps INTEGER NOT NULL,
            artwork_path TEXT,
            display_name TEXT NOT NULL
          )
        ''');

        await database.execute('''
          CREATE TABLE track_stats (
            track_id INTEGER PRIMARY KEY,
            is_favorite INTEGER NOT NULL DEFAULT 0,
            play_count INTEGER NOT NULL DEFAULT 0,
            last_played_at INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await database.execute('''
          CREATE TABLE playlists (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            description TEXT NOT NULL DEFAULT '',
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');

        await database.execute('''
          CREATE TABLE playlist_tracks (
            playlist_id TEXT NOT NULL,
            track_id INTEGER NOT NULL,
            position INTEGER NOT NULL,
            PRIMARY KEY (playlist_id, position)
          )
        ''');

        await database.execute('''
          CREATE TABLE lyrics (
            track_id INTEGER PRIMARY KEY,
            raw_text TEXT NOT NULL,
            offset_ms INTEGER NOT NULL DEFAULT 0,
            updated_at INTEGER NOT NULL
          )
        ''');

        await database.execute('''
          CREATE TABLE lyrics_offsets (
            track_id INTEGER PRIMARY KEY,
            offset_ms INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await database.execute('''
          CREATE TABLE custom_eq_presets (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            band_levels_json TEXT NOT NULL
          )
        ''');

        await database.execute('''
          CREATE TABLE search_history (
            query TEXT PRIMARY KEY,
            timestamp INTEGER NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  // --- Tracks ---

  Future<void> upsertScannedTracks(List<Track> tracks) async {
    final database = await db;
    await database.transaction((txn) async {
      await txn.delete('tracks');
      final batch = txn.batch();
      for (final track in tracks) {
        batch.insert(
          'tracks',
          track.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> updateTrackArtworkPath(int trackId, String? artworkPath) async {
    final database = await db;
    await database.update(
      'tracks',
      {'artwork_path': artworkPath},
      where: 'id = ?',
      whereArgs: [trackId],
    );
  }

  Future<void> updateAlbumArtworkPath(int albumId, String? artworkPath) async {
    if (albumId <= 0) return;
    final database = await db;
    await database.update(
      'tracks',
      {'artwork_path': artworkPath},
      where: 'album_id = ?',
      whereArgs: [albumId],
    );
  }

  Future<void> clearAllArtworkPaths() async {
    final database = await db;
    await database.update('tracks', {'artwork_path': null});
  }

  Future<void> removeTrack(int trackId) async {
    final database = await db;
    await database.transaction((txn) async {
      await txn.delete('tracks', where: 'id = ?', whereArgs: [trackId]);
      await txn.delete('track_stats', where: 'track_id = ?', whereArgs: [trackId]);
      await txn.delete('playlist_tracks', where: 'track_id = ?', whereArgs: [trackId]);
      await txn.delete('lyrics', where: 'track_id = ?', whereArgs: [trackId]);
    });
  }

  Future<List<Track>> loadTracksWithStats() async {
    final database = await db;
    final rows = await database.query('tracks');
    final statRows = await database.query('track_stats');
    final statsById = <int, Map<String, Object?>>{};
    for (final s in statRows) {
      statsById[s['track_id'] as int] = s;
    }
    return rows.map((row) {
      final id = row['id'] as int;
      final st = statsById[id];
      return Track.fromDbMap(
        row,
        isFavorite: ((st?['is_favorite'] as int?) ?? 0) == 1,
        playCount: (st?['play_count'] as int?) ?? 0,
        lastPlayedAt: (st?['last_played_at'] as int?) ?? 0,
      );
    }).toList();
  }

  Future<Map<int, Map<String, int>>> loadAllTrackStats() async {
    final database = await db;
    final rows = await database.query('track_stats');
    final map = <int, Map<String, int>>{};
    for (final row in rows) {
      final id = row['track_id'] as int;
      map[id] = {
        'isFavorite': (row['is_favorite'] as int?) ?? 0,
        'playCount': (row['play_count'] as int?) ?? 0,
        'lastPlayedAt': (row['last_played_at'] as int?) ?? 0,
      };
    }
    return map;
  }

  Future<void> setFavorite(int trackId, bool isFavorite) async {
    final database = await db;
    final existing = await database.query(
      'track_stats',
      where: 'track_id = ?',
      whereArgs: [trackId],
      limit: 1,
    );
    if (existing.isEmpty) {
      await database.insert('track_stats', {
        'track_id': trackId,
        'is_favorite': isFavorite ? 1 : 0,
        'play_count': 0,
        'last_played_at': 0,
      });
    } else {
      await database.update(
        'track_stats',
        {'is_favorite': isFavorite ? 1 : 0},
        where: 'track_id = ?',
        whereArgs: [trackId],
      );
    }
  }

  Future<void> recordPlay(int trackId) async {
    final database = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = await database.query(
      'track_stats',
      where: 'track_id = ?',
      whereArgs: [trackId],
      limit: 1,
    );
    if (existing.isEmpty) {
      await database.insert('track_stats', {
        'track_id': trackId,
        'is_favorite': 0,
        'play_count': 1,
        'last_played_at': now,
      });
    } else {
      final current = (existing.first['play_count'] as int?) ?? 0;
      await database.update(
        'track_stats',
        {
          'play_count': current + 1,
          'last_played_at': now,
        },
        where: 'track_id = ?',
        whereArgs: [trackId],
      );
    }
  }

  Future<void> clearPlaybackHistoryAndCounts() async {
    final database = await db;
    await database.update('track_stats', {
      'play_count': 0,
      'last_played_at': 0,
    });
  }

  // --- Playlists ---

  Future<List<PlaylistModel>> loadPlaylists() async {
    final database = await db;
    final rows = await database.query('playlists', orderBy: 'updated_at DESC');
    final result = <PlaylistModel>[];
    for (final row in rows) {
      final id = row['id'] as String;
      final trackRows = await database.query(
        'playlist_tracks',
        where: 'playlist_id = ?',
        whereArgs: [id],
        orderBy: 'position ASC',
      );
      result.add(PlaylistModel(
        id: id,
        name: row['name'] as String,
        description: (row['description'] as String?) ?? '',
        trackIds: trackRows.map((e) => e['track_id'] as int).toList(),
        createdAt: row['created_at'] as int,
        updatedAt: row['updated_at'] as int,
      ));
    }
    return result;
  }

  Future<void> savePlaylist(PlaylistModel playlist) async {
    final database = await db;
    await database.transaction((txn) async {
      await txn.insert(
        'playlists',
        {
          'id': playlist.id,
          'name': playlist.name,
          'description': playlist.description,
          'created_at': playlist.createdAt,
          'updated_at': playlist.updatedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete(
        'playlist_tracks',
        where: 'playlist_id = ?',
        whereArgs: [playlist.id],
      );
      final batch = txn.batch();
      for (int i = 0; i < playlist.trackIds.length; i++) {
        batch.insert('playlist_tracks', {
          'playlist_id': playlist.id,
          'track_id': playlist.trackIds[i],
          'position': i,
        });
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> deletePlaylist(String playlistId) async {
    final database = await db;
    await database.transaction((txn) async {
      await txn.delete('playlist_tracks', where: 'playlist_id = ?', whereArgs: [playlistId]);
      await txn.delete('playlists', where: 'id = ?', whereArgs: [playlistId]);
    });
  }

  // --- Lyrics ---

  Future<({String rawText, int offsetMs})?> loadSavedLyrics(int trackId) async {
    final database = await db;
    final rows = await database.query(
      'lyrics',
      where: 'track_id = ?',
      whereArgs: [trackId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return (
      rawText: rows.first['raw_text'] as String,
      offsetMs: (rows.first['offset_ms'] as int?) ?? 0,
    );
  }

  Future<void> saveLyrics(int trackId, String rawText, {int offsetMs = 0}) async {
    final database = await db;
    await database.insert(
      'lyrics',
      {
        'track_id': trackId,
        'raw_text': rawText,
        'offset_ms': offsetMs,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteSavedLyrics(int trackId) async {
    final database = await db;
    await database.delete('lyrics', where: 'track_id = ?', whereArgs: [trackId]);
  }

  Future<int> loadLyricsOffset(int trackId) async {
    final database = await db;
    final rows = await database.query(
      'lyrics_offsets',
      where: 'track_id = ?',
      whereArgs: [trackId],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return (rows.first['offset_ms'] as int?) ?? 0;
  }

  Future<void> saveLyricsOffset(int trackId, int offsetMs) async {
    final database = await db;
    await database.insert(
      'lyrics_offsets',
      {'track_id': trackId, 'offset_ms': offsetMs},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- Custom EQ Presets ---

  Future<List<CustomEqPreset>> loadCustomEqPresets() async {
    final database = await db;
    final rows = await database.query('custom_eq_presets', orderBy: 'name COLLATE NOCASE ASC');
    return rows.map((row) {
      final raw = row['band_levels_json'] as String;
      final levels = (jsonDecode(raw) as List<dynamic>).map((e) => (e as num).toInt()).toList();
      return CustomEqPreset(
        id: row['id'] as String,
        name: row['name'] as String,
        bandLevelsMb: levels,
      );
    }).toList();
  }

  Future<void> saveCustomEqPreset(CustomEqPreset preset) async {
    final database = await db;
    await database.insert(
      'custom_eq_presets',
      {
        'id': preset.id,
        'name': preset.name,
        'band_levels_json': jsonEncode(preset.bandLevelsMb),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteCustomEqPreset(String presetId) async {
    final database = await db;
    await database.delete('custom_eq_presets', where: 'id = ?', whereArgs: [presetId]);
  }

  // --- Search history ---

  Future<List<String>> loadSearchHistory({int limit = 12}) async {
    final database = await db;
    final rows = await database.query(
      'search_history',
      orderBy: 'timestamp DESC',
      limit: limit,
    );
    return rows.map((r) => r['query'] as String).toList();
  }

  Future<void> addSearchQuery(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    final database = await db;
    await database.insert(
      'search_history',
      {'query': q, 'timestamp': DateTime.now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removeSearchQuery(String query) async {
    final database = await db;
    await database.delete('search_history', where: 'query = ?', whereArgs: [query]);
  }

  Future<void> clearSearchHistory() async {
    final database = await db;
    await database.delete('search_history');
  }
}
