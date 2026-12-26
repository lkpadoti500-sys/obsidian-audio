package com.obsidianaudio.obsidian_audio

import android.media.audiofx.BassBoost
import android.media.audiofx.Equalizer
import android.media.audiofx.LoudnessEnhancer
import android.media.audiofx.PresetReverb
import android.media.audiofx.Virtualizer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Unified native Android AudioFX controller attached directly to ExoPlayer's
 * active audioSessionId (provided by just_audio).
 *
 * Exposes real hardware-backed:
 *  - Multi-band Equalizer (device's real bands, center frequencies, dB range, presets)
 *  - Bass Boost (0..1000)
 *  - Virtualizer / 3D Surround (0..1000)
 *  - Preset Reverb (None, Small Room .. Plate)
 *  - Loudness Enhancer / Preamp Gain (0..1500 mB)
 */
class AudioEffectsEngine : MethodChannel.MethodCallHandler {

    private var audioSessionId: Int = 0
    private var equalizer: Equalizer? = null
    private var bassBoost: BassBoost? = null
    private var virtualizer: Virtualizer? = null
    private var presetReverb: PresetReverb? = null
    private var loudnessEnhancer: LoudnessEnhancer? = null

    private var eqSupported = false
    private var bassSupported = false
    private var virtualizerSupported = false
    private var reverbSupported = false
    private var loudnessSupported = false

    private var eqEnabled = false
    private var bassEnabled = false
    private var virtualizerEnabled = false
    private var reverbEnabled = false
    private var loudnessEnabled = false

    private var bandLevelsMb: MutableList<Int> = mutableListOf()
    private var bassStrength: Short = 0
    private var virtualizerStrength: Short = 0
    private var reverbPreset: Short = PresetReverb.PRESET_NONE
    private var loudnessGainMb: Int = 0

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "attachSession" -> {
                val sessionId = call.argument<Int>("audioSessionId") ?: 0
                if (sessionId > 0 && sessionId != audioSessionId) {
                    attachToSession(sessionId)
                }
                result.success(getFullState())
            }

            "getState" -> {
                result.success(getFullState())
            }

            "setEqualizerEnabled" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                eqEnabled = enabled
                try {
                    equalizer?.enabled = enabled
                } catch (_: Exception) {}
                result.success(getFullState())
            }

            "setBandLevel" -> {
                val band = call.argument<Int>("band") ?: 0
                val levelMb = call.argument<Int>("levelMb") ?: 0
                try {
                    val eq = equalizer
                    if (eq != null) {
                        val range = eq.bandLevelRange
                        val clamped = levelMb.coerceIn(range[0].toInt(), range[1].toInt()).toShort()
                        eq.setBandLevel(band.toShort(), clamped)
                        if (band in bandLevelsMb.indices) {
                            bandLevelsMb[band] = clamped.toInt()
                        }
                    }
                } catch (_: Exception) {}
                result.success(true)
            }

            "setAllBandLevels" -> {
                val levels = call.argument<List<Int>>("levelsMb") ?: emptyList()
                try {
                    val eq = equalizer
                    if (eq != null) {
                        val range = eq.bandLevelRange
                        levels.forEachIndexed { idx, lvl ->
                            if (idx < eq.numberOfBands) {
                                val clamped = lvl.coerceIn(range[0].toInt(), range[1].toInt()).toShort()
                                eq.setBandLevel(idx.toShort(), clamped)
                                if (idx in bandLevelsMb.indices) {
                                    bandLevelsMb[idx] = clamped.toInt()
                                }
                            }
                        }
                    }
                } catch (_: Exception) {}
                result.success(true)
            }

            "usePreset" -> {
                val presetIndex = call.argument<Int>("presetIndex") ?: 0
                try {
                    val eq = equalizer
                    if (eq != null && presetIndex in 0 until eq.numberOfPresets) {
                        eq.usePreset(presetIndex.toShort())
                        syncBandLevelsFromHardware()
                    }
                } catch (_: Exception) {}
                result.success(getFullState())
            }

            "setBassBoost" -> {
                val enabled = call.argument<Boolean>("enabled") ?: bassEnabled
                val strength = (call.argument<Int>("strength") ?: bassStrength.toInt()).coerceIn(0, 1000).toShort()
                bassEnabled = enabled
                bassStrength = strength
                try {
                    bassBoost?.enabled = enabled && strength > 0
                    if (bassBoost?.strengthSupported == true) {
                        bassBoost?.setStrength(strength)
                    }
                } catch (_: Exception) {}
                result.success(true)
            }

            "setVirtualizer" -> {
                val enabled = call.argument<Boolean>("enabled") ?: virtualizerEnabled
                val strength = (call.argument<Int>("strength") ?: virtualizerStrength.toInt()).coerceIn(0, 1000).toShort()
                virtualizerEnabled = enabled
                virtualizerStrength = strength
                try {
                    virtualizer?.enabled = enabled && strength > 0
                    if (virtualizer?.strengthSupported == true) {
                        virtualizer?.setStrength(strength)
                    }
                } catch (_: Exception) {}
                result.success(true)
            }

            "setReverb" -> {
                val preset = (call.argument<Int>("preset") ?: 0).coerceIn(0, 6).toShort()
                reverbPreset = preset
                reverbEnabled = preset != PresetReverb.PRESET_NONE
                try {
                    presetReverb?.preset = preset
                    presetReverb?.enabled = reverbEnabled
                } catch (_: Exception) {}
                result.success(true)
            }

            "setLoudnessEnhancer" -> {
                val enabled = call.argument<Boolean>("enabled") ?: loudnessEnabled
                val gainMb = (call.argument<Int>("gainMb") ?: loudnessGainMb).coerceIn(0, 1500)
                loudnessEnabled = enabled
                loudnessGainMb = gainMb
                try {
                    loudnessEnhancer?.setTargetGain(gainMb)
                    loudnessEnhancer?.enabled = enabled && gainMb > 0
                } catch (_: Exception) {}
                result.success(true)
            }

            "resetAll" -> {
                resetEffects()
                result.success(getFullState())
            }

            else -> result.notImplemented()
        }
    }

    fun attachToSession(sessionId: Int) {
        release()
        audioSessionId = sessionId

        // Equalizer
        try {
            equalizer = Equalizer(0, sessionId).apply {
                enabled = eqEnabled
                val bands = numberOfBands.toInt()
                val range = bandLevelRange
                if (bandLevelsMb.size == bands) {
                    bandLevelsMb.forEachIndexed { i, lvl ->
                        setBandLevel(i.toShort(), lvl.coerceIn(range[0].toInt(), range[1].toInt()).toShort())
                    }
                } else {
                    bandLevelsMb = MutableList(bands) { i -> getBandLevel(i.toShort()).toInt() }
                }
            }
            eqSupported = true
        } catch (_: Exception) {
            equalizer = null
            eqSupported = false
        }

        // Bass Boost
        try {
            bassBoost = BassBoost(0, sessionId).apply {
                if (strengthSupported) setStrength(bassStrength)
                enabled = bassEnabled && bassStrength > 0
            }
            bassSupported = bassBoost?.strengthSupported ?: false
        } catch (_: Exception) {
            bassBoost = null
            bassSupported = false
        }

        // Virtualizer
        try {
            virtualizer = Virtualizer(0, sessionId).apply {
                if (strengthSupported) setStrength(virtualizerStrength)
                enabled = virtualizerEnabled && virtualizerStrength > 0
            }
            virtualizerSupported = virtualizer?.strengthSupported ?: false
        } catch (_: Exception) {
            virtualizer = null
            virtualizerSupported = false
        }

        // Preset Reverb
        try {
            presetReverb = PresetReverb(0, sessionId).apply {
                preset = reverbPreset
                enabled = reverbEnabled && reverbPreset != PresetReverb.PRESET_NONE
            }
            reverbSupported = true
        } catch (_: Exception) {
            presetReverb = null
            reverbSupported = false
        }

        // Loudness Enhancer
        try {
            loudnessEnhancer = LoudnessEnhancer(sessionId).apply {
                setTargetGain(loudnessGainMb)
                enabled = loudnessEnabled && loudnessGainMb > 0
            }
            loudnessSupported = true
        } catch (_: Exception) {
            loudnessEnhancer = null
            loudnessSupported = false
        }
    }

    private fun syncBandLevelsFromHardware() {
        val eq = equalizer ?: return
        val bands = eq.numberOfBands.toInt()
        bandLevelsMb = MutableList(bands) { i -> eq.getBandLevel(i.toShort()).toInt() }
    }

    private fun resetEffects() {
        eqEnabled = false
        bassEnabled = false
        bassStrength = 0
        virtualizerEnabled = false
        virtualizerStrength = 0
        reverbEnabled = false
        reverbPreset = PresetReverb.PRESET_NONE
        loudnessEnabled = false
        loudnessGainMb = 0
        try {
            equalizer?.let { eq ->
                for (i in 0 until eq.numberOfBands) {
                    eq.setBandLevel(i.toShort(), 0)
                }
                eq.enabled = false
                syncBandLevelsFromHardware()
            }
        } catch (_: Exception) {}
        try {
            bassBoost?.setStrength(0)
            bassBoost?.enabled = false
        } catch (_: Exception) {}
        try {
            virtualizer?.setStrength(0)
            virtualizer?.enabled = false
        } catch (_: Exception) {}
        try {
            presetReverb?.preset = PresetReverb.PRESET_NONE
            presetReverb?.enabled = false
        } catch (_: Exception) {}
        try {
            loudnessEnhancer?.setTargetGain(0)
            loudnessEnhancer?.enabled = false
        } catch (_: Exception) {}
    }

    private fun getFullState(): Map<String, Any?> {
        val bands = mutableListOf<Map<String, Any>>()
        val presets = mutableListOf<String>()
        var minLevelMb = -1500
        var maxLevelMb = 1500

        equalizer?.let { eq ->
            try {
                val range = eq.bandLevelRange
                minLevelMb = range[0].toInt()
                maxLevelMb = range[1].toInt()
                for (i in 0 until eq.numberOfBands) {
                    bands.add(
                        mapOf(
                            "index" to i,
                            "centerFreqHz" to (eq.getCenterFreq(i.toShort()) / 1000),
                            "levelMb" to eq.getBandLevel(i.toShort()).toInt()
                        )
                    )
                }
                for (p in 0 until eq.numberOfPresets) {
                    presets.add(eq.getPresetName(p.toShort()))
                }
            } catch (_: Exception) {}
        }

        return mapOf(
            "audioSessionId" to audioSessionId,
            "eqSupported" to eqSupported,
            "eqEnabled" to eqEnabled,
            "minLevelMb" to minLevelMb,
            "maxLevelMb" to maxLevelMb,
            "bands" to bands,
            "presets" to presets,
            "bassSupported" to bassSupported,
            "bassEnabled" to bassEnabled,
            "bassStrength" to bassStrength.toInt(),
            "virtualizerSupported" to virtualizerSupported,
            "virtualizerEnabled" to virtualizerEnabled,
            "virtualizerStrength" to virtualizerStrength.toInt(),
            "reverbSupported" to reverbSupported,
            "reverbEnabled" to reverbEnabled,
            "reverbPreset" to reverbPreset.toInt(),
            "loudnessSupported" to loudnessSupported,
            "loudnessEnabled" to loudnessEnabled,
            "loudnessGainMb" to loudnessGainMb
        )
    }

    fun release() {
        try { equalizer?.release() } catch (_: Exception) {}
        try { bassBoost?.release() } catch (_: Exception) {}
        try { virtualizer?.release() } catch (_: Exception) {}
        try { presetReverb?.release() } catch (_: Exception) {}
        try { loudnessEnhancer?.release() } catch (_: Exception) {}
        equalizer = null
        bassBoost = null
        virtualizer = null
        presetReverb = null
        loudnessEnhancer = null
    }
}
