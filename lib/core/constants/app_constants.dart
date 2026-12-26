class AppConstants {
  AppConstants._();

  static const String appName = 'Obsidian Audio';
  static const String appVersion = '1.0.0';
  static const String packageId = 'com.obsidianaudio.player';

  // Native MethodChannel & EventChannel names
  static const String mediaStoreChannel = 'com.obsidianaudio.player/media_store';
  static const String audioEffectsChannel = 'com.obsidianaudio.player/audio_effects';
  static const String visualizerMethodChannel = 'com.obsidianaudio.player/visualizer';
  static const String visualizerEventChannel = 'com.obsidianaudio.player/visualizer_stream';

  // AudioService notification channel
  static const String notificationChannelId = 'com.obsidianaudio.player.playback';
  static const String notificationChannelName = 'Obsidian Audio Playback';

  // Smart playlist virtual IDs
  static const String smartFavoritesId = '__smart_favorites__';
  static const String smartMostPlayedId = '__smart_most_played__';
  static const String smartRecentlyPlayedId = '__smart_recently_played__';
  static const String smartRecentlyAddedId = '__smart_recently_added__';

  // Android Auto browse tree IDs
  static const String autoRootId = '__root__';
  static const String autoRecentId = '__auto_recent__';
  static const String autoFavoritesId = '__auto_favorites__';
  static const String autoAllSongsId = '__auto_all_songs__';
  static const String autoAlbumsId = '__auto_albums__';
  static const String autoArtistsId = '__auto_artists__';
  static const String autoPlaylistsId = '__auto_playlists__';
  static const String autoFoldersId = '__auto_folders__';

  // Supported audio extensions (for reference & display)
  static const List<String> supportedFormats = [
    'MP3',
    'FLAC',
    'M4A',
    'AAC',
    'WAV',
    'OGG',
    'OPUS',
    'ALAC',
    'AIFF',
    'WMA',
  ];

  // SharedPreferences keys
  static const String prefSettingsKey = 'obsidian_settings_v1';
  static const String prefPlaybackStateKey = 'obsidian_playback_state_v1';
  static const String prefEffectsStateKey = 'obsidian_effects_state_v1';
}
