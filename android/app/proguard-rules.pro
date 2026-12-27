# Flutter wrapper & embedding
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn com.google.android.play.core.**

# Lk Music native Kotlin layer
-keep class com.obsidianaudio.obsidian_audio.** { *; }

# audio_service & MediaBrowserService / MediaButtonReceiver
-keep class com.ryanheise.audioservice.** { *; }
-keep class androidx.media.** { *; }
-keep class androidx.media3.** { *; }
-keep class android.support.v4.media.** { *; }
-dontwarn androidx.media3.**

# just_audio
-keep class com.ryanheise.just_audio.** { *; }

# sqflite & SQLite
-keep class com.tekartik.sqflite.** { *; }

# permission_handler
-keep class com.baseflow.permissionhandler.** { *; }

# FileProvider
-keep class androidx.core.content.FileProvider { *; }
