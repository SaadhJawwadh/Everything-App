package com.saadhjawwadh.notebook.voice

/**
 * Lazy JNI bridge to `libtinyasr_ffi.so` for native Android consumers
 * ([EverythingVoiceImeService] and [FloatingVoiceBubbleService]).
 *
 * The native library is only loaded when a user actually invokes voice dictation.
 */
object TinyAsrNative {
    @Volatile
    private var loaded: Boolean = false

    @Volatile
    private var loadFailed: Boolean = false

    @Synchronized
    fun ensureLoaded(): Boolean {
        if (loaded) return true
        if (loadFailed) return false
        return try {
            System.loadLibrary("tinyasr_ffi")
            loaded = true
            true
        } catch (_: Throwable) {
            loadFailed = true
            false
        }
    }

    external fun nativeVersion(): Int
    external fun nativePinBigCores(): Int
    external fun nativeLoadModel(asrPath: String, vadPath: String, paraPath: String?): Long
    external fun nativeFreeModel(modelPtr: Long)
    external fun nativeStartSession(
        modelPtr: Long,
        lang: String,
        contextTitle: String?,
        contextDesc: String?
    ): Long
    external fun nativePushAudio(sessionPtr: Long, pcm: FloatArray, length: Int): String?
    external fun nativeFinishSession(sessionPtr: Long): String?
    external fun nativeFreeSession(sessionPtr: Long)
    external fun nativeLoadLid(lidPath: String, vadPath: String?): Long
    external fun nativeDetectLanguage(
        lidPtr: Long,
        pcm: FloatArray,
        length: Int,
        candidatesCsv: String
    ): String?
    external fun nativeFreeLid(lidPtr: Long)
}
