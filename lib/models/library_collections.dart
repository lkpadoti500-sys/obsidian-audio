import '../core/utils/formatters.dart';
import 'track.dart';

class AlbumItem {
  final int albumId;
  final String name;
  final String artist;
  final int year;
  final String? artworkPath;
  final List<Track> tracks;

  const AlbumItem({
    required this.albumId,
    required this.name,
    required this.artist,
    required this.year,
    this.artworkPath,
    required this.tracks,
  });

  int get trackCount => tracks.length;

  Duration get totalDuration =>
      Duration(milliseconds: tracks.fold<int>(0, (sum, t) => sum + t.durationMs));

  Track get representativeTrack => tracks.first;
}

class ArtistItem {
  final String name;
  final int albumCount;
  final String? artworkPath;
  final List<Track> tracks;

  const ArtistItem({
    required this.name,
    required this.albumCount,
    this.artworkPath,
    required this.tracks,
  });

  int get trackCount => tracks.length;

  Duration get totalDuration =>
      Duration(milliseconds: tracks.fold<int>(0, (sum, t) => sum + t.durationMs));

  Track get representativeTrack => tracks.first;
}

class GenreItem {
  final String name;
  final List<Track> tracks;

  const GenreItem({required this.name, required this.tracks});

  int get trackCount => tracks.length;

  String? get artworkPath {
    for (final t in tracks) {
      if (t.artworkPath != null && t.artworkPath!.isNotEmpty) return t.artworkPath;
    }
    return null;
  }

  Duration get totalDuration =>
      Duration(milliseconds: tracks.fold<int>(0, (sum, t) => sum + t.durationMs));
}

class FolderInfo {
  final String path;
  final List<Track> tracks;

  const FolderInfo({required this.path, required this.tracks});

  String get name => Formatters.folderDisplayName(path);

  int get trackCount => tracks.length;

  Duration get totalDuration =>
      Duration(milliseconds: tracks.fold<int>(0, (sum, t) => sum + t.durationMs));

  int get totalBytes => tracks.fold<int>(0, (sum, t) => sum + t.sizeBytes);
}

class FolderTreeNode {
  final String name;
  final String path;
  final List<FolderTreeNode> subfolders;
  final List<Track> directTracks;
  final int recursiveTrackCount;

  const FolderTreeNode({
    required this.name,
    required this.path,
    required this.subfolders,
    required this.directTracks,
    required this.recursiveTrackCount,
  });

  List<Track> allTracksRecursive() {
    final result = <Track>[...directTracks];
    for (final sub in subfolders) {
      result.addAll(sub.allTracksRecursive());
    }
    return result;
  }
}
