package com.obsidianaudio.obsidian_audio

import android.media.audiofx.Visualizer
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.hypot
import kotlin.math.log10

/**
 * Optional real Android FFT Visualizer attached to the active ExoPlayer audio session.
 * Activated ONLY when the user explicitly enables Live FFT Visualizer and grants
 * RECORD_AUDIO permission. Emits normalized [0..1] magnitude bins across 24 bands.
 */
class VisualizerEngine : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private var visualizer: Visualizer? = null
    private var eventSink: EventChannel.EventSink? = null
    private var currentSessionId: Int = 0
    private var running: Boolean = false
    private val binCount = 24

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> {
                val sessionId = call.argument<Int>("audioSessionId") ?: 0
                if (sessionId <= 0) {
                    result.success(false)
                    return
                }
                result.success(startCapture(sessionId))
            }
            "stop" -> {
                stopCapture()
                result.success(true)
            }
            "isRunning" -> result.success(running)
            else -> result.notImplemented()
        }
    }

    private fun startCapture(sessionId: Int): Boolean {
        if (running && currentSessionId == sessionId) return true
        stopCapture()
        currentSessionId = sessionId
        return try {
            val sizeRange = Visualizer.getCaptureSizeRange()
            val captureSize = 512.coerceIn(sizeRange[0], sizeRange[1])
            visualizer = Visualizer(sessionId).apply {
                this.captureSize = captureSize
                setDataCaptureListener(
                    object : Visualizer.OnDataCaptureListener {
                        override fun onWaveFormDataCapture(
                            v: Visualizer?,
                            waveform: ByteArray?,
                            samplingRate: Int
                        ) {}

                        override fun onFftDataCapture(
                            v: Visualizer?,
                            fft: ByteArray?,
                            samplingRate: Int
                        ) {
                            val sink = eventSink ?: return
                            if (fft == null || fft.size < 4) return
                            val bins = computeBands(fft)
                            android.os.Handler(android.os.Looper.getMainLooper()).post {
                                sink.success(bins)
                            }
                        }
                    },
                    (Visualizer.getMaxCaptureRate() / 2).coerceAtLeast(10000),
                    false,
                    true
                )
                enabled = true
            }
            running = true
            true
        } catch (_: Exception) {
            stopCapture()
            false
        }
    }

    private fun computeBands(fft: ByteArray): List<Double> {
        val n = fft.size / 2
        val mags = DoubleArray(n)
        for (i in 1 until n) {
            val r = fft[2 * i].toDouble()
            val im = fft[2 * i + 1].toDouble()
            val mag = hypot(r, im)
            mags[i] = if (mag > 0.0) (20.0 * log10(mag + 1.0)) / 48.0 else 0.0
        }
        // Logarithmic band mapping for musical frequency distribution
        val result = ArrayList<Double>(binCount)
        val usable = (n - 1).coerceAtLeast(1)
        for (b in 0 until binCount) {
            val startFrac = Math.pow(b.toDouble() / binCount, 2.0)
            val endFrac = Math.pow((b + 1).toDouble() / binCount, 2.0)
            val start = (1 + (startFrac * usable).toInt()).coerceIn(1, n - 1)
            val end = (1 + (endFrac * usable).toInt()).coerceIn(start, n - 1)
            var peak = 0.0
            for (k in start..end) {
                if (mags[k] > peak) peak = mags[k]
            }
            result.add(peak.coerceIn(0.0, 1.0))
        }
        return result
    }

    fun stopCapture() {
        running = false
        try {
            visualizer?.enabled = false
            visualizer?.release()
        } catch (_: Exception) {}
        visualizer = null
    }
}
