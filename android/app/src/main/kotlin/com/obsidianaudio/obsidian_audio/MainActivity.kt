package com.obsidianaudio.obsidian_audio

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * MainActivity extends AudioServiceActivity so audio_service shares the FlutterEngine
 * with the background MediaBrowserServiceCompat (notifications, lock screen, Android Auto).
 */
class MainActivity : AudioServiceActivity() {

    private val mediaStoreChannelName = "com.obsidianaudio.player/media_store"
    private val effectsChannelName = "com.obsidianaudio.player/audio_effects"
    private val visualizerMethodChannelName = "com.obsidianaudio.player/visualizer"
    private val visualizerEventChannelName = "com.obsidianaudio.player/visualizer_stream"

    private var scanner: MediaStoreAudioScanner? = null
    private var effectsEngine: AudioEffectsEngine? = null
    private var visualizerEngine: VisualizerEngine? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        scanner = MediaStoreAudioScanner(applicationContext) { this }
        MethodChannel(messenger, mediaStoreChannelName).setMethodCallHandler(scanner)

        effectsEngine = AudioEffectsEngine()
        MethodChannel(messenger, effectsChannelName).setMethodCallHandler(effectsEngine)

        visualizerEngine = VisualizerEngine()
        MethodChannel(messenger, visualizerMethodChannelName).setMethodCallHandler(visualizerEngine)
        EventChannel(messenger, visualizerEventChannelName).setStreamHandler(visualizerEngine)
    }

    override fun onDestroy() {
        visualizerEngine?.stopCapture()
        effectsEngine?.release()
        scanner?.dispose()
        super.onDestroy()
    }
}
