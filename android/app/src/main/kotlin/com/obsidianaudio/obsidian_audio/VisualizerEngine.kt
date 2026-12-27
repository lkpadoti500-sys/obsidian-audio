package com.obsidianaudio.obsidian_audio

import android.media.audiofx.Visualizer
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.hypot
import kotlin.math.log10
import kotlin.math.pow

/**
 * Real Android audio Visualizer attached to ExoPlayer's active audioSessionId.
 *
 * Emits both:
 *  - `bins`: 48 logarithmically mapped FFT spectrum magnitudes [0.0 .. 1.0]
 *  - `wave`: 64 normalized time-domain waveform samples [-1.0 .. 1.0]
 *  - `bass`: smoothed low-frequency energy [0.0 .. 1.0] for pulse/ring effects
 *
 * Uses Android's Visualizer API when RECORD_AUDIO permission is granted.
 */
class VisualizerEngine : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private var visualizer: Visualizer? = null
    private var eventSink: EventChannel.EventSink? = null
    private var currentSessionId: Int = 0
    private var running: Boolean = false
    private val mainHandler = Handler(Looper.getMainLooper())

    private val binCount = 48
    private val waveCount = 64
    private val smoothedBins = DoubleArray(binCount)
    private var latestWave = DoubleArray(waveCount)
    private var smoothedBass = 0.0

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
            val captureSize = 1024.coerceIn(sizeRange[0], sizeRange[1])
            visualizer = Visualizer(sessionId).apply {
                this.captureSize = captureSize
                setScalingMode(Visualizer.SCALING_MODE_NORMALIZED)
                setDataCaptureListener(
                    object : Visualizer.OnDataCaptureListener {
                        override fun onWaveFormDataCapture(
                            v: Visualizer?,
                            waveform: ByteArray?,
                            samplingRate: Int
                        ) {
                            if (waveform == null || waveform.isEmpty()) return
                            val samples = DoubleArray(waveCount)
                            val step = waveform.size.toDouble() / waveCount
                            for (i in 0 until waveCount) {
                                val idx = (i * step).toInt().coerceIn(0, waveform.size - 1)
                                // Unsigned byte 0..255 centered at 128 -> [-1.0..1.0]
                                val raw = (waveform[idx].toInt() and 0xFF) - 128
                                samples[i] = (raw / 128.0).coerceIn(-1.0, 1.0)
                            }
                            latestWave = samples
                        }

                        override fun onFftDataCapture(
                            v: Visualizer?,
                            fft: ByteArray?,
                            samplingRate: Int
                        ) {
                            val sink = eventSink ?: return
                            if (fft == null || fft.size < 4) return
                            val bins = computeBands(fft)
                            var bassSum = 0.0
                            val bassBins = 6.coerceAtMost(bins.size)
                            for (i in 0 until bassBins) bassSum += bins[i]
                            val bassRaw = (bassSum / bassBins).coerceIn(0.0, 1.0)
                            smoothedBass = if (bassRaw > smoothedBass) {
                                smoothedBass * 0.25 + bassRaw * 0.75
                            } else {
                                smoothedBass * 0.78 + bassRaw * 0.22
                            }
                            val payload = mapOf(
                                "bins" to bins,
                                "wave" to latestWave.toList(),
                                "bass" to smoothedBass
                            )
                            mainHandler.post {
                                sink.success(payload)
                            }
                        }
                    },
                    (Visualizer.getMaxCaptureRate() * 3 / 4).coerceAtLeast(15000),
                    true,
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
            mags[i] = if (mag > 0.0) (20.0 * log10(mag + 1.0)) / 44.0 else 0.0
        }

        val result = ArrayList<Double>(binCount)
        val usable = (n - 1).coerceAtLeast(1)
        for (b in 0 until binCount) {
            val startFrac = (b.toDouble() / binCount).pow(1.85)
            val endFrac = ((b + 1).toDouble() / binCount).pow(1.85)
            val start = (1 + (startFrac * usable).toInt()).coerceIn(1, n - 1)
            val end = (1 + (endFrac * usable).toInt()).coerceIn(start, n - 1)
            var peak = 0.0
            for (k in start..end) {
                if (mags[k] > peak) peak = mags[k]
            }
            // Fast attack, smooth decay for crisp visual response
            val clamped = peak.coerceIn(0.0, 1.0)
            val prev = smoothedBins[b]
            val smooth = if (clamped >= prev) {
                prev * 0.22 + clamped * 0.78
            } else {
                prev * 0.72 + clamped * 0.28
            }
            smoothedBins[b] = smooth
            result.add(smooth)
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
        smoothedBins.fill(0.0)
        latestWave = DoubleArray(waveCount)
        smoothedBass = 0.0
    }
}
