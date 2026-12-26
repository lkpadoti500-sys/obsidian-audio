# Obsidian Audio

A production-ready, **100% offline** Android music player built with **Flutter**, **Dart**, and native **Kotlin** Android audio APIs. Designed around a true pitch-black AMOLED aesthetic (`#000000`), Obsidian Audio requires **zero internet access, zero accounts, zero cloud services, and zero tracking**.

## Key Features

- **Modern AMOLED UI** — Pitch-black backgrounds, hairline borders, 6 selectable accent presets, dynamic dominant-hue accent extraction from album art, compact/comfortable track rows, and blurred atmospheric Now Playing backdrop.
- **Native Local Audio Scanning** — Custom Kotlin `MediaStore` scanner (`MediaStoreAudioScanner.kt`) supporting MP3, FLAC, M4A, AAC, WAV, OGG, OPUS, ALAC, AIFF, and WMA with embedded artwork extraction/caching, folder cover fallback (`cover.jpg` / `folder.jpg`), duration/size filters, and folder exclusion rules.
- **Background Playback & System Controls** — `just_audio` (ExoPlayer) + `audio_service` (`MediaBrowserServiceCompat`) + `audio_session` providing foreground media notifications, lock screen controls, custom favorite/repeat notification actions, Bluetooth/headset media buttons, configurable audio focus (pause / duck / ignore), and pause on headphone disconnect.
- **Android Auto Support** — Declares `com.google.android.gms.car.application` (`automotive_app_desc.xml`), `FileProvider` offline artwork URIs, and exposes a real browsable hierarchy (`Recently Played`, `Favorites`, `All Songs`, `Albums`, `Artists`, `Playlists`, `Folders`) plus offline search.
- **Playlists & Queue Management** — Smart playlists (`Favorites`, `Recently Played`, `Most Played`, `Recently Added`) and custom SQLite-backed playlists with create, rename/edit, duplicate, delete, multi-track picker, drag-to-reorder, swipe-to-remove, and offline `.m3u` / `.m3u8` import & export via Android Storage Access Framework.
- **Equalizer & Real Audio Effects** — Unified Kotlin `AudioEffectsEngine.kt` attached directly to ExoPlayer's `audioSessionId`: multi-band hardware `Equalizer` with live cubic-bezier frequency response curve, device presets + custom saved presets, `BassBoost`, `Virtualizer` (3D Surround), `PresetReverb`, and `LoudnessEnhancer` preamp gain, plus ExoPlayer playback speed (0.5x–2.0x), pitch (0.5x–2.0x), and skip silence.
- **Offline Synced Lyrics** — Automatic resolution order: user-saved SQLite lyrics → sidecar `.lrc` (same folder or `Lyrics/` subfolder) → embedded audio tags (ID3v2 `USLT`, FLAC Vorbis `LYRICS`, MP4 `©lyr`) → sidecar `.txt`. Includes auto-scroll, tap-to-seek, offset tuner (`±200ms`), font size controls, `.lrc`/`.txt` import, and a built-in editor with live playback timestamp stamping.
- **Sleep Timer** — Presets (5–90 min), custom hours/minutes picker, "End of current track" mode, real gradual audio fade-out over the final N seconds, live countdown indicator, "+5 min" extend, and cancel.
- **Dual-Mode Folder Browser** — Switch between hierarchical **Directory Tree** navigation (with breadcrumbs) and **Flat Folder List**, with play/shuffle/queue/playlist/exclude-from-scan actions.
- **Optional Live FFT Visualizer** — Real Android `Visualizer` FFT spectrum capture (`VisualizerEngine.kt`), disabled by default and only requesting `RECORD_AUDIO` if explicitly turned on in Settings.
- **Persistent Playback** — Automatically saves and restores queue, original shuffle order, current track, playback position, shuffle mode, repeat mode, speed, and pitch across app restarts.
- **Fully Functional Settings** — Appearance, audio focus, playback transitions, scan thresholds, excluded folder manager, artwork cache size & clear, permission status indicators, battery optimization exemption shortcut, and history/settings reset.

## Architecture

```text
android/app/src/main/
├── AndroidManifest.xml                  # Offline manifest (NO INTERNET permission)
├── kotlin/com/obsidianaudio/obsidian_audio/
│   ├── MainActivity.kt                  # Extends AudioServiceActivity, wires channels
│   ├── MediaStoreAudioScanner.kt        # MediaStore, artwork cache, metadata, ringtone, delete
│   ├── AudioEffectsEngine.kt            # Equalizer, BassBoost, Virtualizer, Reverb, Loudness
│   └── VisualizerEngine.kt              # Optional real FFT Visualizer EventChannel
└── res/
    ├── drawable/                        # Monochrome notification & adaptive launcher icons
    ├── raw/keep.xml                     # Preserves notification & launcher drawables
    └── xml/
        ├── automotive_app_desc.xml      # Android Auto media app declaration
        └── file_paths.xml               # FileProvider for cached offline artwork

lib/
├── main.dart                            # AudioService init, providers, AMOLED MaterialApp
├── core/
│   ├── constants/app_constants.dart
│   ├── theme/                           # AMOLED theme system & pure-Dart palette extractor
│   └── utils/                           # Formatters, LRC parser, embedded lyrics reader, M3U codec
├── models/                              # Track, collections, Playlist, Lyrics, AudioFX, Settings
├── services/                            # SQLite DB, native channels, LyricsService, AudioHandler
├── providers/                           # Settings, Library, Playlist, Player, Equalizer
├── widgets/                             # Artwork, TrackTile, MiniPlayer, Queue, SleepTimer, EQ curve
└── screens/                             # Home, Library, Folders, Playlists, Search, Now Playing, Lyrics, EQ, Settings
```

## Offline Privacy & Permissions

The release manifest (`android/app/src/main/AndroidManifest.xml`) requests **no `INTERNET` permission**.

| Permission | Purpose |
| --- | --- |
| `READ_MEDIA_AUDIO` / `READ_EXTERNAL_STORAGE` (≤ API 32) | Scan local audio files from device storage |
| `POST_NOTIFICATIONS` | Display lock screen & notification media controls (Android 13+) |
| `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_MEDIA_PLAYBACK` | Uninterrupted background audio playback |
| `WAKE_LOCK` | Keep CPU awake during screen-off playback |
| `MODIFY_AUDIO_SETTINGS` | Enable Android hardware audio effects |
| `RECORD_AUDIO` | Optional; requested **only** if user enables Live FFT Visualizer |
| `WRITE_SETTINGS` | Optional; requested only when using "Set as Ringtone" |
| `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` | Optional shortcut for background playback stability |

## Prerequisites & Build Instructions

### Requirements
- Flutter 3.41+ (tested with Flutter `3.50.0`, Dart `3.14.0`)
- OpenJDK 17 or 21
- Android SDK (`compileSdk 37`, `targetSdk 36`, `minSdk 24`)

### Run Tests & Analyzer
```bash
flutter pub get
flutter analyze
flutter test
```

### Build Release APK
```bash
flutter build apk --release
```
The compiled APK is generated at:
```text
build/app/outputs/flutter-apk/app-release.apk
```

### Build Split-per-ABI APKs (smaller downloads)
```bash
flutter build apk --release --split-per-abi
```

### Signing for Store Distribution
`android/app/build.gradle.kts` currently signs release builds with the default debug keystore so `flutter build apk --release` produces an immediately installable APK. For Play Store or production distribution, replace `signingConfigs.getByName("debug")` with your release keystore configuration via `android/key.properties`.

## Testing Note on Real Devices vs. Emulators
Audio hardware effects (`Equalizer`, `BassBoost`, `Virtualizer`, `PresetReverb`, `LoudnessEnhancer`) and the live FFT `Visualizer` depend on the Android device's audio driver. Unsupported effects are automatically detected and clearly labeled in the Equalizer screen.
