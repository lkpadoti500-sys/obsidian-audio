import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/amoled_theme.dart';
import 'providers/equalizer_provider.dart';
import 'providers/library_provider.dart';
import 'providers/player_provider.dart';
import 'providers/playlist_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/app_shell.dart';
import 'services/database_service.dart';
import 'services/lyrics_service.dart';
import 'services/native_effects_service.dart';
import 'services/native_media_service.dart';
import 'services/obsidian_audio_handler.dart';
import 'services/playback_persistence_service.dart';
import 'services/visualizer_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Edge-to-edge pitch-black AMOLED system bars
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF050507),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Core offline services
  final databaseService = DatabaseService();
  final nativeMediaService = NativeMediaService();
  final nativeEffectsService = NativeEffectsService();
  final visualizerService = VisualizerService();
  final lyricsService = LyricsService(databaseService, nativeMediaService);
  final persistenceService = PlaybackPersistenceService();

  // Background audio service + MediaSession + lock screen + Android Auto
  final audioHandler = await AudioService.init<ObsidianAudioHandler>(
    builder: () => ObsidianAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: AppConstants.notificationChannelId,
      androidNotificationChannelName: AppConstants.notificationChannelName,
      androidNotificationChannelDescription: 'Controls for offline music playback',
      androidNotificationIcon: 'drawable/ic_stat_music',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: true,
      androidShowNotificationBadge: false,
      preloadArtwork: true,
    ),
  );
  await audioHandler.initialize();

  // Providers
  final settingsProvider = SettingsProvider();
  await settingsProvider.load();

  final libraryProvider = LibraryProvider(databaseService, nativeMediaService);
  final playlistProvider = PlaylistProvider(databaseService);
  final playerProvider = PlayerProvider(
    audioHandler,
    persistenceService,
    libraryProvider,
  );
  final equalizerProvider = EqualizerProvider(nativeEffectsService, databaseService);

  // Connect Android Auto media browser callbacks to live providers
  audioHandler.libraryProvider = () => libraryProvider.tracks;
  audioHandler.playlistsProvider = () => playlistProvider.allPlaylistsForAuto(libraryProvider.tracks);

  playerProvider.initialize();
  playerProvider.attachSettings(settingsProvider.settings);
  equalizerProvider.initialize(audioHandler.androidAudioSessionIdStream);

  await playlistProvider.load();
  await libraryProvider.initialize(settingsProvider.settings);
  await playerProvider.restoreLastSession(
    autoPlay: settingsProvider.settings.resumeOnStartup,
  );

  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: databaseService),
        Provider.value(value: nativeMediaService),
        Provider.value(value: nativeEffectsService),
        Provider.value(value: visualizerService),
        Provider.value(value: lyricsService),
        ChangeNotifierProvider.value(value: settingsProvider),
        ChangeNotifierProvider.value(value: libraryProvider),
        ChangeNotifierProvider.value(value: playlistProvider),
        ChangeNotifierProvider.value(value: playerProvider),
        ChangeNotifierProvider.value(value: equalizerProvider),
      ],
      child: const ObsidianAudioApp(),
    ),
  );
}

class ObsidianAudioApp extends StatelessWidget {
  const ObsidianAudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final player = context.watch<PlayerProvider>();
    final accent = player.effectiveAccent(settings);

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: AmoledTheme.build(accent),
      theme: AmoledTheme.build(accent),
      home: const AppShell(),
    );
  }
}
