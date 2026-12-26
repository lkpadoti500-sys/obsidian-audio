import 'package:flutter_test/flutter_test.dart';
import 'package:obsidian_audio/core/utils/formatters.dart';
import 'package:obsidian_audio/models/app_settings.dart';
import 'package:obsidian_audio/models/audio_effects_state.dart';
import 'package:obsidian_audio/models/track.dart';

void main() {
  test('Formatters format durations, file sizes, frequencies, and codecs accurately', () {
    expect(Formatters.duration(const Duration(seconds: 75)), '1:15');
    expect(Formatters.duration(const Duration(hours: 1, minutes: 2, seconds: 5)), '1:02:05');
    expect(Formatters.totalDurationHuman(const Duration(hours: 2, minutes: 14)), '2h 14m');
    expect(Formatters.fileSize(512), '512 B');
    expect(Formatters.fileSize(2048), '2.0 KB');
    expect(Formatters.fileSize(5 * 1024 * 1024), '5.0 MB');
    expect(Formatters.sampleRate(44100), '44.1 kHz');
    expect(Formatters.sampleRate(96000), '96 kHz');
    expect(Formatters.frequencyLabel(60), '60');
    expect(Formatters.frequencyLabel(3600), '3.6k');
    expect(Formatters.audioCodecFromPathOrMime('/a/b/song.flac', ''), 'FLAC');
    expect(Formatters.audioCodecFromPathOrMime('/a/b/song', 'audio/mpeg'), 'MP3');
    expect(Formatters.safeFileName('My:Mix/2026?*'), 'My_Mix_2026__');
  });

  test('AppSettings JSON round-trip preserves all preferences', () {
    const original = AppSettings(
      accentPresetId: 'violet',
      dynamicArtworkAccent: false,
      showRemainingTime: true,
      compactTrackRows: true,
      lyricsFontSize: 24,
      audioFocusBehavior: AudioFocusBehavior.duck,
      pauseOnHeadsetDisconnect: false,
      resumeOnStartup: true,
      skipSilence: true,
      sleepTimerFadeSeconds: 20,
      minTrackDurationSec: 30,
      minTrackSizeKb: 500,
      excludedFolders: ['/storage/emulated/0/WhatsApp/Media'],
      trackSortField: TrackSortField.artist,
      trackSortAscending: false,
      liveFftVisualizerEnabled: true,
    );
    final restored = AppSettings.fromJson(original.toJson());
    expect(restored.accentPresetId, 'violet');
    expect(restored.dynamicArtworkAccent, isFalse);
    expect(restored.audioFocusBehavior, AudioFocusBehavior.duck);
    expect(restored.excludedFolders, ['/storage/emulated/0/WhatsApp/Media']);
    expect(restored.trackSortField, TrackSortField.artist);
    expect(restored.trackSortAscending, isFalse);
    expect(restored.liveFftVisualizerEnabled, isTrue);
  });

  test('Track quality badges and CustomEqPreset serialization work properly', () {
    const track = Track(
      id: 42,
      title: 'HiRes Track',
      artist: 'Synth',
      albumArtist: 'Synth',
      album: 'Analog',
      albumId: 1,
      artistId: 1,
      genre: 'Ambient',
      durationMs: 240000,
      sizeBytes: 32000000,
      filePath: '/music/hires.flac',
      folderPath: '/music',
      contentUri: 'content://media/42',
      mimeType: 'audio/flac',
      year: 2026,
      trackNumber: 1,
      discNumber: 1,
      dateAdded: 100,
      dateModified: 100,
      composer: '',
      bitrateKbps: 1411,
      sampleRateHz: 96000,
      bitsPerSample: 24,
      displayName: 'hires.flac',
    );
    expect(track.isLossless, isTrue);
    expect(track.qualityBadge, 'FLAC • 24-bit • 96 kHz');

    const preset = CustomEqPreset(id: 'p1', name: 'Punchy', bandLevelsMb: [400, 200, 0, 150, 300]);
    final rt = CustomEqPreset.fromJson(preset.toJson());
    expect(rt.name, 'Punchy');
    expect(rt.bandLevelsMb, [400, 200, 0, 150, 300]);
  });
}
