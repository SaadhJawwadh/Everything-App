package com.saadhjawwadh.notebook.voice

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

data class VoiceLanguageConfig(
    val code: String,
    val name: String,
    val shortCode: String,
    val packFile: String
)

/**
 * Shared native configuration store synced from Flutter (`voice_native_config`),
 * reading downloaded TinyASR model files from `filesDir/voice_models`
 * (the exact path used by Flutter `path_provider`'s `getApplicationSupportDirectory()`).
 */
object VoiceNativeStore {
    private const val PREFS_NAME = "voice_native_config"
    private const val KEY_ENABLED = "voice_input_enabled"
    private const val KEY_LANGUAGES_JSON = "selected_languages_json"
    private const val KEY_ACTIVE_LANGUAGE = "active_language"
    private const val KEY_AUTO_PARAGRAPH = "auto_paragraph"
    private const val KEY_AUTO_DETECT = "auto_detect"
    private const val KEY_FILLER_CLEANUP = "filler_cleanup"
    private const val KEY_BUBBLE_ENABLED = "floating_bubble_enabled"

    const val VAD_FILE = "silero_vad.onnx"
    const val PARA_FILE = "tinypar.tpar"
    const val LID_FILE = "tinylid.bin"

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun getModelsDir(context: Context): File =
        File(context.applicationContext.filesDir, "voice_models")

    fun getVadPath(context: Context): String? {
        val file = File(getModelsDir(context), VAD_FILE)
        return if (file.exists() && file.length() > 0L) file.absolutePath else null
    }

    fun getParaPath(context: Context): String? {
        if (!isAutoParagraphEnabled(context)) return null
        val file = File(getModelsDir(context), PARA_FILE)
        return if (file.exists() && file.length() > 0L) file.absolutePath else null
    }

    fun getLidPath(context: Context): String? {
        if (!isAutoDetectEnabled(context)) return null
        val file = File(getModelsDir(context), LID_FILE)
        return if (file.exists() && file.length() > 0L) file.absolutePath else null
    }

    fun getPackPath(context: Context, packFile: String): String? {
        val file = File(getModelsDir(context), packFile)
        return if (file.exists() && file.length() > 0L) file.absolutePath else null
    }

    fun syncFromFlutter(
        context: Context,
        enabled: Boolean,
        languagesJson: String,
        activeLanguage: String,
        autoParagraph: Boolean,
        autoDetect: Boolean,
        fillerCleanup: Boolean,
        floatingBubbleEnabled: Boolean
    ) {
        prefs(context).edit()
            .putBoolean(KEY_ENABLED, enabled)
            .putString(KEY_LANGUAGES_JSON, languagesJson)
            .putString(KEY_ACTIVE_LANGUAGE, activeLanguage)
            .putBoolean(KEY_AUTO_PARAGRAPH, autoParagraph)
            .putBoolean(KEY_AUTO_DETECT, autoDetect)
            .putBoolean(KEY_FILLER_CLEANUP, fillerCleanup)
            .putBoolean(KEY_BUBBLE_ENABLED, floatingBubbleEnabled)
            .apply()
    }

    fun isEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ENABLED, false)

    fun getActiveLanguage(context: Context): String =
        prefs(context).getString(KEY_ACTIVE_LANGUAGE, "auto") ?: "auto"

    fun setActiveLanguage(context: Context, code: String) {
        prefs(context).edit().putString(KEY_ACTIVE_LANGUAGE, code).apply()
    }

    fun isAutoParagraphEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_AUTO_PARAGRAPH, true)

    fun isAutoDetectEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_AUTO_DETECT, true)

    fun isFillerCleanupEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_FILLER_CLEANUP, true)

    fun isFloatingBubbleEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_BUBBLE_ENABLED, false)

    fun setFloatingBubbleEnabled(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean(KEY_BUBBLE_ENABLED, enabled).apply()
    }

    fun getInstalledLanguages(context: Context): List<VoiceLanguageConfig> {
        val dir = getModelsDir(context)
        if (!dir.exists() || getVadPath(context) == null) return emptyList()

        val rawJson = prefs(context).getString(KEY_LANGUAGES_JSON, "[]") ?: "[]"
        val out = mutableListOf<VoiceLanguageConfig>()
        try {
            val arr = JSONArray(rawJson)
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val code = obj.optString("code").trim()
                val name = obj.optString("name").ifBlank { code }
                val shortCode = obj.optString("shortCode").ifBlank { code.uppercase() }
                val packFile = obj.optString("packFile").trim()
                if (code.isNotEmpty() && packFile.isNotEmpty()) {
                    val file = File(dir, packFile)
                    if (file.exists() && file.length() > 0L) {
                        out.add(VoiceLanguageConfig(code, name, shortCode, packFile))
                    }
                }
            }
        } catch (_: Exception) {
        }

        if (out.isNotEmpty()) return out

        // Fallback if user has packs on disk before Flutter re-synced metadata
        val fallbackPacks = listOf(
            "en-ru-uk.tzf" to VoiceLanguageConfig("en", "English", "EN", "en-ru-uk.tzf"),
            "ta-te-kn-ml.tzf" to VoiceLanguageConfig("ta", "Tamil", "TA", "ta-te-kn-ml.tzf"),
            "gu-bn-pa-si-or-as.tzf" to VoiceLanguageConfig("si", "Sinhala", "SI", "gu-bn-pa-si-or-as.tzf"),
            "fr-de.tzf" to VoiceLanguageConfig("fr", "French", "FR", "fr-de.tzf"),
            "en-es-it-pt.tzf" to VoiceLanguageConfig("es", "Spanish", "ES", "en-es-it-pt.tzf"),
            "zh.tzf" to VoiceLanguageConfig("zh-Hans", "Chinese", "ZH", "zh.tzf")
        )
        for ((filename, cfg) in fallbackPacks) {
            val f = File(dir, filename)
            if (f.exists() && f.length() > 0L) {
                out.add(cfg)
            }
        }
        return out
    }

    fun hasRequiredModels(context: Context): Boolean =
        getVadPath(context) != null && getInstalledLanguages(context).isNotEmpty()

    fun cycleLanguage(context: Context): String {
        val installed = getInstalledLanguages(context)
        if (installed.isEmpty()) return "auto"
        val options = buildList {
            if (installed.size >= 2 && getLidPath(context) != null) add("auto")
            installed.forEach { add(it.code) }
        }
        val current = getActiveLanguage(context)
        val idx = options.indexOf(current)
        val next = options[(idx + 1) % options.size]
        setActiveLanguage(context, next)
        return next
    }

    fun formatLanguagePill(context: Context, code: String): String {
        if (code == "auto") return "AUTO"
        val match = getInstalledLanguages(context).firstOrNull {
            it.code.equals(code, ignoreCase = true)
        }
        return match?.shortCode ?: code.substringBefore('-').uppercase()
    }
}
