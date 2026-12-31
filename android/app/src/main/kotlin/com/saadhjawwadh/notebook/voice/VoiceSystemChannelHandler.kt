package com.saadhjawwadh.notebook.voice

import android.Manifest
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.provider.Settings
import android.view.inputmethod.InputMethodManager
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Flutter MethodChannel handler bridging system-wide voice typing settings
 * and the Android IME status/picker.
 */
class VoiceSystemChannelHandler(private val context: Context) {
    companion object {
        const val CHANNEL = "com.saadhjawwadh.notebook/voice_system"
    }

    private var channel: MethodChannel? = null

    fun register(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, CHANNEL).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "syncVoiceConfig" -> {
                        VoiceNativeStore.syncFromFlutter(
                            context = context,
                            enabled = call.argument<Boolean>("enabled") ?: false,
                            languagesJson = call.argument<String>("languagesJson") ?: "[]",
                            activeLanguage = call.argument<String>("activeLanguage") ?: "auto",
                            autoParagraph = call.argument<Boolean>("autoParagraph") ?: true,
                            autoDetect = call.argument<Boolean>("autoDetect") ?: true,
                            fillerCleanup = call.argument<Boolean>("fillerCleanup") ?: true
                        )
                        result.success(true)
                    }
                    "getSystemVoiceStatus" -> {
                        result.success(buildStatusMap())
                    }
                    "openImeSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_INPUT_METHOD_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            context.startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "showImePicker" -> {
                        try {
                            val imm = context.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
                            imm?.showInputMethodPicker()
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    fun dispose() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    private fun buildStatusMap(): Map<String, Boolean> {
        val imm = context.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
        val imeId = ComponentName(context, EverythingVoiceImeService::class.java).flattenToShortString()
        val enabledList = imm?.enabledInputMethodList ?: emptyList()
        val isImeEnabled = enabledList.any {
            it.id == imeId || it.packageName == context.packageName
        }
        val defaultIme = Settings.Secure.getString(
            context.contentResolver,
            Settings.Secure.DEFAULT_INPUT_METHOD
        ).orEmpty()
        val isImeSelected = defaultIme.startsWith(context.packageName)
        val hasMic = ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        return mapOf(
            "isImeEnabled" to isImeEnabled,
            "isImeSelected" to isImeSelected,
            "hasMicPermission" to hasMic
        )
    }
}
