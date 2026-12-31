package com.saadhjawwadh.notebook.voice

import android.annotation.SuppressLint
import android.content.Context
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.sqrt

/**
 * Shared offline TinyASR dictation controller powering both [EverythingVoiceImeService]
 * and [FloatingVoiceBubbleService]. Reuses downloaded packs from [VoiceNativeStore],
 * caches the loaded model briefly for instant repeat dictations, and automatically
 * frees model RAM after 90 seconds of inactivity.
 */
class NativeVoiceSessionController(private val appContext: Context) {

    enum class State {
        IDLE,
        LOADING,
        LISTENING,
        FINALIZING,
        ERROR
    }

    interface Listener {
        fun onStateChanged(state: State)
        fun onLanguageResolved(langCode: String)
        fun onAudioLevel(level: Float)
        fun onPartialTranscript(text: String)
        fun onFinalTranscript(text: String)
        fun onError(message: String)
    }

    companion object {
        private const val SAMPLE_RATE = 16000
        private const val CHUNK_SAMPLES = 1600 // 100 ms
        private const val AUTO_DETECT_TARGET_SAMPLES = SAMPLE_RATE * 2 // ~2s speech
        private const val IDLE_EVICT_MS = 90_000L
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val engineExecutor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "TinyAsrNativeEngine").apply { isDaemon = true }
    }
    private val processor = VoiceTranscriptProcessor()
    private val isRecording = AtomicBoolean(false)

    @Volatile private var listener: Listener? = null
    @Volatile private var state: State = State.IDLE
    private var captureThread: Thread? = null
    private var activeRecorder: AudioRecord? = null

    // Accessed strictly on engineExecutor
    private var cachedModelPtr: Long = 0L
    private var cachedPackPath: String? = null
    private var cachedParaPath: String? = null
    private var cachedLidPtr: Long = 0L
    private var cachedLidPath: String? = null
    private var activeSessionPtr: Long = 0L
    private var awaitingAutoDetect: Boolean = false
    private val autoDetectSamples = mutableListOf<Float>()
    private var sessionLanguages: List<VoiceLanguageConfig> = emptyList()
    private var sessionVadPath: String? = null
    private var sessionParaPath: String? = null
    private var sessionLidPath: String? = null

    private val evictRunnable = Runnable {
        engineExecutor.execute {
            if (activeSessionPtr == 0L) {
                freeLoadedModelsOnEngine()
            }
        }
    }

    fun getState(): State = state

    fun isActive(): Boolean =
        state == State.LOADING || state == State.LISTENING || state == State.FINALIZING

    fun setListener(l: Listener?) {
        listener = l
    }

    fun start(requestedLanguage: String? = null) {
        if (isActive()) return
        mainHandler.removeCallbacks(evictRunnable)

        if (!VoiceNativeStore.hasRequiredModels(appContext)) {
            emitError("Download a voice language pack in Everything App first.")
            return
        }
        if (!TinyAsrNative.ensureLoaded()) {
            emitError("Offline voice engine could not be loaded on this device.")
            return
        }

        val installed = VoiceNativeStore.getInstalledLanguages(appContext)
        val vadPath = VoiceNativeStore.getVadPath(appContext)
        if (installed.isEmpty() || vadPath == null) {
            emitError("Voice model files are missing.")
            return
        }

        val paraPath = VoiceNativeStore.getParaPath(appContext)
        val lidPath = VoiceNativeStore.getLidPath(appContext)
        val chosen = requestedLanguage ?: VoiceNativeStore.getActiveLanguage(appContext)

        updateState(State.LOADING)
        engineExecutor.execute {
            freeActiveSessionOnEngine()
            processor.reset()
            autoDetectSamples.clear()
            sessionLanguages = installed
            sessionVadPath = vadPath
            sessionParaPath = paraPath
            sessionLidPath = lidPath

            val useAuto = chosen == "auto" && installed.size >= 2 && lidPath != null
            if (useAuto) {
                awaitingAutoDetect = true
                emitLanguage("auto")
                updateState(State.LISTENING)
                startAudioCapture()
            } else {
                val target = installed.firstOrNull {
                    it.code.equals(chosen, ignoreCase = true)
                } ?: installed.first()
                awaitingAutoDetect = false
                if (openSessionForLanguageOnEngine(target)) {
                    emitLanguage(target.code)
                    updateState(State.LISTENING)
                    startAudioCapture()
                }
            }
        }
    }

    fun stopAndFinalize() {
        if (!isActive()) return
        stopAudioCapture()
        updateState(State.FINALIZING)
        engineExecutor.execute {
            try {
                if (awaitingAutoDetect) {
                    runAutoDetectAndReplayOnEngine()
                }
                if (activeSessionPtr != 0L) {
                    val eventsJson = TinyAsrNative.nativeFinishSession(activeSessionPtr)
                    processor.applyEventsJson(eventsJson)
                    freeActiveSessionOnEngine()
                }
                val removeFillers = VoiceNativeStore.isFillerCleanupEnabled(appContext)
                val finalRaw = processor.snapshot().fullText
                val polished = VoiceTranscriptProcessor.polishTranscript(finalRaw, removeFillers)
                updateState(State.IDLE)
                scheduleIdleEviction()
                mainHandler.post { listener?.onFinalTranscript(polished) }
            } catch (e: Throwable) {
                freeActiveSessionOnEngine()
                emitError(e.message ?: "Voice finalization failed.")
            }
        }
    }

    fun cancel() {
        stopAudioCapture()
        engineExecutor.execute {
            awaitingAutoDetect = false
            autoDetectSamples.clear()
            freeActiveSessionOnEngine()
            processor.reset()
            updateState(State.IDLE)
            scheduleIdleEviction()
        }
    }

    fun release() {
        stopAudioCapture()
        mainHandler.removeCallbacks(evictRunnable)
        listener = null
        engineExecutor.execute {
            awaitingAutoDetect = false
            autoDetectSamples.clear()
            freeLoadedModelsOnEngine()
        }
        engineExecutor.shutdown()
    }

    private fun openSessionForLanguageOnEngine(lang: VoiceLanguageConfig): Boolean {
        val packPath = VoiceNativeStore.getPackPath(appContext, lang.packFile)
        val vadPath = sessionVadPath
        if (packPath == null || vadPath == null) {
            emitError("Language pack for ${lang.name} is missing.")
            return false
        }

        if (cachedModelPtr == 0L || cachedPackPath != packPath || cachedParaPath != sessionParaPath) {
            freeLoadedModelOnlyOnEngine()
            val ptr = TinyAsrNative.nativeLoadModel(packPath, vadPath, sessionParaPath)
            if (ptr == 0L) {
                emitError("Could not load ${lang.name} voice model.")
                return false
            }
            cachedModelPtr = ptr
            cachedPackPath = packPath
            cachedParaPath = sessionParaPath
        }

        val sessionPtr = TinyAsrNative.nativeStartSession(cachedModelPtr, lang.code, null, null)
        if (sessionPtr == 0L) {
            emitError("Could not start recognition for ${lang.name}.")
            return false
        }
        activeSessionPtr = sessionPtr
        return true
    }

    private fun runAutoDetectAndReplayOnEngine() {
        awaitingAutoDetect = false
        val candidates = sessionLanguages
        if (candidates.isEmpty()) return

        var resolved = candidates.first()
        val lidPath = sessionLidPath
        if (lidPath != null && candidates.size >= 2 && autoDetectSamples.isNotEmpty()) {
            if (cachedLidPtr == 0L || cachedLidPath != lidPath) {
                freeLoadedLidOnlyOnEngine()
                val lidPtr = TinyAsrNative.nativeLoadLid(lidPath, sessionVadPath)
                if (lidPtr != 0L) {
                    cachedLidPtr = lidPtr
                    cachedLidPath = lidPath
                }
            }
            if (cachedLidPtr != 0L) {
                val buf = autoDetectSamples.toFloatArray()
                val csv = candidates.joinToString(",") { it.code }
                val detected = TinyAsrNative.nativeDetectLanguage(cachedLidPtr, buf, buf.size, csv)
                if (!detected.isNullOrBlank()) {
                    resolved = candidates.firstOrNull {
                        it.code.equals(detected, ignoreCase = true)
                    } ?: resolved
                }
            }
        }

        if (openSessionForLanguageOnEngine(resolved)) {
            emitLanguage(resolved.code)
            if (autoDetectSamples.isNotEmpty()) {
                val replay = autoDetectSamples.toFloatArray()
                autoDetectSamples.clear()
                val json = TinyAsrNative.nativePushAudio(activeSessionPtr, replay, replay.size)
                if (json != null) {
                    val snap = processor.applyEventsJson(json)
                    mainHandler.post { listener?.onPartialTranscript(snap.fullText) }
                }
            }
        } else {
            autoDetectSamples.clear()
        }
    }

    @SuppressLint("MissingPermission")
    private fun startAudioCapture() {
        stopAudioCapture()
        val minBuf = AudioRecord.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        if (minBuf == AudioRecord.ERROR || minBuf == AudioRecord.ERROR_BAD_VALUE) {
            emitError("Microphone does not support 16 kHz recording.")
            return
        }

        val bufferSize = maxOf(minBuf * 2, CHUNK_SAMPLES * 2 * 4)
        var recorder = createRecorder(MediaRecorder.AudioSource.VOICE_RECOGNITION, bufferSize)
        if (recorder == null || recorder.state != AudioRecord.STATE_INITIALIZED) {
            recorder?.release()
            recorder = createRecorder(MediaRecorder.AudioSource.MIC, bufferSize)
        }
        if (recorder == null || recorder.state != AudioRecord.STATE_INITIALIZED) {
            recorder?.release()
            emitError("Could not access the microphone.")
            return
        }

        activeRecorder = recorder
        isRecording.set(true)

        captureThread = Thread({
            val shortBuf = ShortArray(CHUNK_SAMPLES)
            try {
                recorder.startRecording()
                if (recorder.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
                    emitError("Microphone failed to start.")
                    return@Thread
                }
                while (isRecording.get()) {
                    val read = recorder.read(shortBuf, 0, CHUNK_SAMPLES)
                    if (read > 0) {
                        val floats = FloatArray(read)
                        var sumSq = 0.0
                        for (i in 0 until read) {
                            val s = (shortBuf[i] / 32768.0f).coerceIn(-1.0f, 1.0f)
                            floats[i] = s
                            sumSq += s * s
                        }
                        val rms = sqrt(sumSq / read).toFloat()
                        val level = (rms * 4.5f).coerceIn(0f, 1f)
                        mainHandler.post { listener?.onAudioLevel(level) }

                        engineExecutor.execute {
                            if (!isRecording.get() && state != State.FINALIZING) return@execute
                            if (awaitingAutoDetect) {
                                for (s in floats) autoDetectSamples.add(s)
                                if (autoDetectSamples.size >= AUTO_DETECT_TARGET_SAMPLES) {
                                    runAutoDetectAndReplayOnEngine()
                                }
                            } else if (activeSessionPtr != 0L) {
                                val json = TinyAsrNative.nativePushAudio(activeSessionPtr, floats, read)
                                if (json != null) {
                                    val snap = processor.applyEventsJson(json)
                                    mainHandler.post { listener?.onPartialTranscript(snap.fullText) }
                                }
                            }
                        }
                    } else if (read < 0) {
                        break
                    }
                }
            } catch (_: SecurityException) {
                emitError("Microphone permission denied.")
            } catch (e: Exception) {
                if (isRecording.get()) {
                    emitError(e.message ?: "Audio capture error.")
                }
            } finally {
                isRecording.set(false)
                try {
                    if (recorder.recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                        recorder.stop()
                    }
                } catch (_: Exception) {
                }
                try {
                    recorder.release()
                } catch (_: Exception) {
                }
                if (activeRecorder === recorder) activeRecorder = null
            }
        }, "TinyAsrNativeCapture").apply {
            isDaemon = true
            priority = Thread.MAX_PRIORITY - 1
        }
        captureThread?.start()
    }

    @SuppressLint("MissingPermission")
    private fun createRecorder(source: Int, bufferSize: Int): AudioRecord? {
        return try {
            AudioRecord(
                source,
                SAMPLE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                bufferSize
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun stopAudioCapture() {
        isRecording.set(false)
        val recorder = activeRecorder
        activeRecorder = null
        try {
            if (recorder != null && recorder.recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                recorder.stop()
            }
        } catch (_: Exception) {
        }
        val t = captureThread
        captureThread = null
        if (t != null && t !== Thread.currentThread()) {
            try {
                t.join(250)
            } catch (_: InterruptedException) {
            }
        }
    }

    private fun freeActiveSessionOnEngine() {
        if (activeSessionPtr != 0L) {
            TinyAsrNative.nativeFreeSession(activeSessionPtr)
            activeSessionPtr = 0L
        }
    }

    private fun freeLoadedModelOnlyOnEngine() {
        freeActiveSessionOnEngine()
        if (cachedModelPtr != 0L) {
            TinyAsrNative.nativeFreeModel(cachedModelPtr)
            cachedModelPtr = 0L
            cachedPackPath = null
            cachedParaPath = null
        }
    }

    private fun freeLoadedLidOnlyOnEngine() {
        if (cachedLidPtr != 0L) {
            TinyAsrNative.nativeFreeLid(cachedLidPtr)
            cachedLidPtr = 0L
            cachedLidPath = null
        }
    }

    private fun freeLoadedModelsOnEngine() {
        freeLoadedModelOnlyOnEngine()
        freeLoadedLidOnlyOnEngine()
    }

    private fun scheduleIdleEviction() {
        mainHandler.removeCallbacks(evictRunnable)
        mainHandler.postDelayed(evictRunnable, IDLE_EVICT_MS)
    }

    private fun updateState(newState: State) {
        state = newState
        mainHandler.post { listener?.onStateChanged(newState) }
    }

    private fun emitLanguage(code: String) {
        mainHandler.post { listener?.onLanguageResolved(code) }
    }

    private fun emitError(message: String) {
        state = State.ERROR
        mainHandler.post {
            listener?.onStateChanged(State.ERROR)
            listener?.onError(message)
        }
    }
}
