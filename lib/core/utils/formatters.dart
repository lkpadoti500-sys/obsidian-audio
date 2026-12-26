class Formatters {
  Formatters._();

  static String duration(Duration d) {
    final totalSeconds = d.inSeconds.clamp(0, 86400 * 10);
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  static String durationMs(int ms) => duration(Duration(milliseconds: ms));

  static String totalDurationHuman(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    if (minutes > 0) {
      return '$minutes min';
    }
    return '${d.inSeconds} sec';
  }

  static String fileSize(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB'];
    double size = bytes.toDouble();
    int unitIdx = 0;
    while (size >= 1024 && unitIdx < units.length - 1) {
      size /= 1024;
      unitIdx++;
    }
    if (unitIdx == 0) return '$bytes B';
    return '${size.toStringAsFixed(size >= 100 ? 0 : 1)} ${units[unitIdx]}';
  }

  static String sampleRate(int? hz) {
    if (hz == null || hz <= 0) return 'Unknown';
    if (hz >= 1000) {
      final khz = hz / 1000.0;
      return khz == khz.roundToDouble()
          ? '${khz.toInt()} kHz'
          : '${khz.toStringAsFixed(1)} kHz';
    }
    return '$hz Hz';
  }

  static String frequencyLabel(int hz) {
    if (hz >= 1000) {
      final khz = hz / 1000.0;
      return khz == khz.roundToDouble()
          ? '${khz.toInt()}k'
          : '${khz.toStringAsFixed(1)}k';
    }
    return '$hz';
  }

  static String audioCodecFromPathOrMime(String path, String mime) {
    final lowerPath = path.toLowerCase();
    final dot = lowerPath.lastIndexOf('.');
    if (dot != -1 && dot < lowerPath.length - 1) {
      final ext = lowerPath.substring(dot + 1).toUpperCase();
      if (const {
        'MP3', 'FLAC', 'M4A', 'AAC', 'WAV', 'OGG', 'OPUS', 'WMA', 'ALAC', 'AIFF', 'AIF', 'APE', 'DSF', 'DFF'
      }.contains(ext)) {
        return ext == 'AIF' ? 'AIFF' : ext;
      }
    }
    final lowerMime = mime.toLowerCase();
    if (lowerMime.contains('flac')) return 'FLAC';
    if (lowerMime.contains('mpeg') || lowerMime.contains('mp3')) return 'MP3';
    if (lowerMime.contains('mp4') || lowerMime.contains('m4a')) return 'M4A';
    if (lowerMime.contains('aac')) return 'AAC';
    if (lowerMime.contains('opus')) return 'OPUS';
    if (lowerMime.contains('ogg') || lowerMime.contains('vorbis')) return 'OGG';
    if (lowerMime.contains('wav') || lowerMime.contains('x-wav')) return 'WAV';
    if (lowerMime.contains('wma')) return 'WMA';
    return 'AUDIO';
  }

  static String safeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    return cleaned.isEmpty ? 'playlist' : cleaned;
  }

  static String lrcTimestamp(Duration d) {
    final totalMs = d.inMilliseconds.clamp(0, 359999999);
    final minutes = totalMs ~/ 60000;
    final seconds = (totalMs % 60000) ~/ 1000;
    final centis = (totalMs % 1000) ~/ 10;
    return '[${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}.${centis.toString().padLeft(2, '0')}]';
  }

  static String folderDisplayName(String folderPath) {
    if (folderPath.isEmpty) return 'Unknown Folder';
    final trimmed = folderPath.endsWith('/') && folderPath.length > 1
        ? folderPath.substring(0, folderPath.length - 1)
        : folderPath;
    final slash = trimmed.lastIndexOf('/');
    if (slash == -1 || slash == trimmed.length - 1) return trimmed;
    return trimmed.substring(slash + 1);
  }
}
