package com.saadhjawwadh.notebook

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.sqrt

/**
 * Streams 16 kHz mono float32 PCM audio chunks and normalized RMS levels to Flutter
 * for on-device TinyASR transcription. Zero audio is recorded unless a Dart listener
 * explicitly subscribes to [STREAM_CHANNEL].
 */
class VoiceAudioStreamHandler : EventChannel.StreamHandler {
    companion object {
        const val METHOD_CHANNEL = "com.saadhjawwadh.notebook/voice_audio"
        const val STREAM_CHANNEL = "com.saadhjawwadh.notebook/voice_audio_stream"
        private const val SAMPLE_RATE = 16000
        private const val CHUNK_SAMPLES = 1600 // 100 ms per frame
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val isRecording = AtomicBoolean(false)
    private var captureThread: Thread? = null
    private var activeRecorder: AudioRecord? = null
    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null

    fun register(messenger: BinaryMessenger) {
        methodChannel = MethodChannel(messenger, METHOD_CHANNEL).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSupported" -> result.success(true)
                    "stopCapture" -> {
                        stopCapture()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        eventChannel = EventChannel(messenger, STREAM_CHANNEL).also { channel ->
            channel.setStreamHandler(this)
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        if (events == null) return
        stopCapture()
        startCapture(events)
    }

    override fun onCancel(arguments: Any?) {
        stopCapture()
    }

    fun dispose() {
        stopCapture()
        methodChannel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        methodChannel = null
        eventChannel = null
    }

    @SuppressLint("MissingPermission")
    private fun startCapture(events: EventChannel.EventSink) {
        val minBuf = AudioRecord.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        if (minBuf == AudioRecord.ERROR || minBuf == AudioRecord.ERROR_BAD_VALUE) {
            postError(events, "AUDIO_CONFIG_ERROR", "Device does not support 16 kHz mono audio recording.")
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
            postError(events, "AUDIO_INIT_ERROR", "Could not initialize microphone recorder.")
            return
        }

        activeRecorder = recorder
        isRecording.set(true)

        val thread = Thread({
            val shortBuffer = ShortArray(CHUNK_SAMPLES)
            val byteBuffer = ByteBuffer.allocate(CHUNK_SAMPLES * 4).order(ByteOrder.LITTLE_ENDIAN)
            try {
                recorder.startRecording()
                if (recorder.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
                    postError(events, "AUDIO_START_ERROR", "Microphone recording failed to start.")
                    return@Thread
                }

                while (isRecording.get()) {
                    val read = recorder.read(shortBuffer, 0, CHUNK_SAMPLES)
                    if (read > 0) {
                        byteBuffer.clear()
                        var sumSquares = 0.0
                        for (i in 0 until read) {
                            val sample = (shortBuffer[i] / 32768.0f).coerceIn(-1.0f, 1.0f)
                            byteBuffer.putFloat(sample)
                            sumSquares += sample * sample
                        }
                        val rms = sqrt(sumSquares / read)
                        val level = (rms * 4.5).coerceIn(0.0, 1.0)
                        val pcmBytes = ByteArray(read * 4)
                        System.arraycopy(byteBuffer.array(), 0, pcmBytes, 0, read * 4)

                        if (isRecording.get()) {
                            mainHandler.post {
                                if (isRecording.get()) {
                                    events.success(
                                        mapOf(
                                            "pcm" to pcmBytes,
                                            "level" to level
                                        )
                                    )
                                }
                            }
                        }
                    } else if (read < 0) {
                        if (isRecording.get()) {
                            postError(events, "AUDIO_READ_ERROR", "Audio stream read error ($read).")
                        }
                        break
                    }
                }
            } catch (e: SecurityException) {
                postError(events, "MIC_PERMISSION_DENIED", "Microphone permission was denied.")
            } catch (e: Exception) {
                if (isRecording.get()) {
                    postError(events, "AUDIO_CAPTURE_ERROR", e.message ?: "Unexpected audio capture error.")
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
                if (activeRecorder === recorder) {
                    activeRecorder = null
                }
            }
        }, "TinyAsrAudioCapture").apply {
            isDaemon = true
            priority = Thread.MAX_PRIORITY - 1
        }

        captureThread = thread
        thread.start()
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

    private fun stopCapture() {
        isRecording.set(false)
        val recorder = activeRecorder
        activeRecorder = null
        try {
            if (recorder != null && recorder.recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                recorder.stop()
            }
        } catch (_: Exception) {
        }
        val thread = captureThread
        captureThread = null
        if (thread != null && thread !== Thread.currentThread()) {
            try {
                thread.join(300)
            } catch (_: InterruptedException) {
            }
        }
        try {
            recorder?.release()
        } catch (_: Exception) {
        }
    }

    private fun postError(events: EventChannel.EventSink, code: String, message: String) {
        mainHandler.post {
            try {
                events.error(code, message, null)
            } catch (_: Exception) {
            }
        }
    }
}
