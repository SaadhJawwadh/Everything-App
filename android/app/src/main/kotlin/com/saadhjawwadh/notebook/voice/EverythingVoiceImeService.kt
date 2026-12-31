package com.saadhjawwadh.notebook.voice

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.inputmethodservice.InputMethodService
import android.os.Build
import android.text.InputType
import android.view.HapticFeedbackConstants
import android.view.View
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.ImageButton
import android.widget.ProgressBar
import android.widget.TextView
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.saadhjawwadh.notebook.MainActivity
import com.saadhjawwadh.notebook.R

/**
 * Play-Store-safe system-wide offline voice input method powered by Telegram TinyASR.
 *
 * Uses the official Android [InputMethodService] API (`InputConnection.commitText`)
 * so users can dictate offline into WhatsApp, Gmail, Chrome, Telegram, and any other
 * app without Accessibility permissions.
 */
class EverythingVoiceImeService : InputMethodService(), NativeVoiceSessionController.Listener {

    private var controller: NativeVoiceSessionController? = null
    private var rootView: View? = null
    private var transcriptView: TextView? = null
    private var langPill: TextView? = null
    private var setupBtn: TextView? = null
    private var levelBar: ProgressBar? = null
    private var micButton: View? = null
    private var micLabel: TextView? = null
    private var isPasswordField: Boolean = false
    private var lastComposing: String = ""

    override fun onCreate() {
        super.onCreate()
        controller = NativeVoiceSessionController(applicationContext).also {
            it.setListener(this)
        }
    }

    override fun onCreateInputView(): View {
        val view = layoutInflater.inflate(R.layout.ime_everything_voice, null)
        val density = resources.displayMetrics.density
        val basePadH = (14 * density).toInt()
        val basePadTop = (10 * density).toInt()
        val basePadBottom = (14 * density).toInt()
        ViewCompat.setOnApplyWindowInsetsListener(view) { v, insets ->
            val navBottom = insets.getInsets(WindowInsetsCompat.Type.navigationBars()).bottom
            v.setPadding(basePadH, basePadTop, basePadH, basePadBottom + navBottom)
            insets
        }
        rootView = view
        transcriptView = view.findViewById(R.id.ime_voice_transcript)
        langPill = view.findViewById(R.id.ime_voice_lang_pill)
        setupBtn = view.findViewById(R.id.ime_voice_setup_btn)
        levelBar = view.findViewById(R.id.ime_voice_level)
        micButton = view.findViewById(R.id.ime_btn_mic)
        micLabel = view.findViewById(R.id.ime_btn_mic_label)

        langPill?.setOnClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
            val next = VoiceNativeStore.cycleLanguage(this)
            langPill?.text = VoiceNativeStore.formatLanguagePill(this, next)
            if (controller?.isActive() == true) {
                controller?.cancel()
                clearComposing()
                controller?.start(next)
            }
        }

        setupBtn?.setOnClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
            openVoiceSettings()
        }

        view.findViewById<ImageButton>(R.id.ime_btn_switch_kb)?.setOnClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
            switchBackToPreviousKeyboard()
        }

        micButton?.setOnClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
            handleMicTap()
        }

        val backspaceBtn = view.findViewById<ImageButton>(R.id.ime_btn_backspace)
        backspaceBtn?.setOnClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
            deleteOneCharOrComposing()
        }
        backspaceBtn?.setOnLongClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
            deletePreviousWord()
            true
        }

        view.findViewById<ImageButton>(R.id.ime_btn_send)?.setOnClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
            commitCurrentActionOrNewline()
        }

        refreshHeaderAndStatus()
        return view
    }

    override fun onStartInputView(info: EditorInfo?, restarting: Boolean) {
        super.onStartInputView(info, restarting)
        isPasswordField = isPasswordInput(info)
        lastComposing = ""
        refreshHeaderAndStatus()
    }

    override fun onFinishInputView(finishingInput: Boolean) {
        super.onFinishInputView(finishingInput)
        if (controller?.isActive() == true) {
            controller?.cancel()
        }
        clearComposing()
    }

    override fun onDestroy() {
        controller?.release()
        controller = null
        super.onDestroy()
    }

    private fun handleMicTap() {
        if (isPasswordField) {
            transcriptView?.setText(R.string.voice_ime_password_blocked)
            return
        }
        if (!hasMicPermission()) {
            transcriptView?.text = "Grant microphone permission in Everything App first."
            openVoiceSettings()
            return
        }
        if (!VoiceNativeStore.hasRequiredModels(this)) {
            transcriptView?.text = "Download a language pack in Everything App first."
            openVoiceSettings()
            return
        }
        val ctrl = controller ?: return
        if (ctrl.isActive()) {
            ctrl.stopAndFinalize()
        } else {
            lastComposing = ""
            ctrl.start(VoiceNativeStore.getActiveLanguage(this))
        }
    }

    private fun refreshHeaderAndStatus() {
        val activeLang = VoiceNativeStore.getActiveLanguage(this)
        langPill?.text = VoiceNativeStore.formatLanguagePill(this, activeLang)
        levelBar?.progress = 0

        when {
            isPasswordField -> {
                transcriptView?.setText(R.string.voice_ime_password_blocked)
                micButton?.alpha = 0.45f
                micLabel?.setText(R.string.voice_ime_tap_speak)
            }
            !VoiceNativeStore.hasRequiredModels(this) -> {
                transcriptView?.text = "No offline language pack installed yet. Tap Setup."
                micButton?.alpha = 0.55f
                micLabel?.setText(R.string.voice_ime_tap_speak)
            }
            !hasMicPermission() -> {
                transcriptView?.text = "Microphone permission needed. Tap Setup."
                micButton?.alpha = 0.55f
                micLabel?.setText(R.string.voice_ime_tap_speak)
            }
            else -> {
                transcriptView?.setText(R.string.voice_ime_ready_hint)
                micButton?.alpha = 1.0f
                micLabel?.setText(R.string.voice_ime_tap_speak)
            }
        }
    }

    private fun isPasswordInput(info: EditorInfo?): Boolean {
        info ?: return false
        val inputClass = info.inputType and InputType.TYPE_MASK_CLASS
        val variation = info.inputType and InputType.TYPE_MASK_VARIATION
        return when (inputClass) {
            InputType.TYPE_CLASS_TEXT -> variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
                variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD ||
                variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD
            InputType.TYPE_CLASS_NUMBER -> variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD
            else -> false
        }
    }

    private fun hasMicPermission(): Boolean =
        ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED

    private fun switchBackToPreviousKeyboard() {
        if (controller?.isActive() == true) {
            controller?.cancel()
            clearComposing()
        }
        val switched = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            switchToPreviousInputMethod()
        } else {
            false
        }
        if (!switched) {
            val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
            imm?.showInputMethodPicker()
        }
    }

    private fun openVoiceSettings() {
        val intent = Intent(this, MainActivity::class.java).apply {
            action = "com.saadhjawwadh.notebook.OPEN_VOICE_SETTINGS"
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        startActivity(intent)
    }

    private fun deleteOneCharOrComposing() {
        val ic = currentInputConnection ?: return
        if (lastComposing.isNotEmpty()) {
            ic.finishComposingText()
            lastComposing = ""
        }
        ic.deleteSurroundingText(1, 0)
    }

    private fun deletePreviousWord() {
        val ic = currentInputConnection ?: return
        val before = ic.getTextBeforeCursor(40, 0)?.toString() ?: return
        if (before.isEmpty()) return
        val trimmed = before.trimEnd()
        val lastSpace = trimmed.lastIndexOfAny(charArrayOf(' ', '\n', '\t'))
        val deleteCount = if (lastSpace >= 0) before.length - lastSpace - 1 else before.length
        if (deleteCount > 0) {
            ic.deleteSurroundingText(deleteCount, 0)
        }
    }

    private fun commitCurrentActionOrNewline() {
        val ic = currentInputConnection ?: return
        val sent = ic.performEditorAction(
            (currentInputEditorInfo?.imeOptions ?: 0) and EditorInfo.IME_MASK_ACTION
        )
        if (!sent) {
            ic.commitText("\n", 1)
        }
    }

    private fun clearComposing() {
        if (lastComposing.isNotEmpty()) {
            currentInputConnection?.setComposingText("", 1)
            currentInputConnection?.finishComposingText()
            lastComposing = ""
        }
    }

    override fun onStateChanged(state: NativeVoiceSessionController.State) {
        when (state) {
            NativeVoiceSessionController.State.LOADING -> {
                transcriptView?.text = "Loading offline voice model..."
                micLabel?.setText(R.string.voice_ime_stop)
            }
            NativeVoiceSessionController.State.LISTENING -> {
                if (lastComposing.isEmpty()) {
                    transcriptView?.setText(R.string.voice_ime_listening)
                }
                micLabel?.setText(R.string.voice_ime_stop)
            }
            NativeVoiceSessionController.State.FINALIZING -> {
                transcriptView?.text = "Polishing..."
                levelBar?.progress = 0
            }
            NativeVoiceSessionController.State.IDLE -> {
                micLabel?.setText(R.string.voice_ime_tap_speak)
                levelBar?.progress = 0
            }
            NativeVoiceSessionController.State.ERROR -> {
                micLabel?.setText(R.string.voice_ime_tap_speak)
                levelBar?.progress = 0
            }
        }
    }

    override fun onLanguageResolved(langCode: String) {
        langPill?.text = VoiceNativeStore.formatLanguagePill(this, langCode)
    }

    override fun onAudioLevel(level: Float) {
        levelBar?.progress = (level * 100f).toInt().coerceIn(0, 100)
    }

    override fun onPartialTranscript(text: String) {
        if (text.isBlank()) return
        lastComposing = text
        transcriptView?.text = text
        currentInputConnection?.setComposingText(text, 1)
    }

    override fun onFinalTranscript(text: String) {
        val ic = currentInputConnection
        if (text.isBlank()) {
            clearComposing()
            transcriptView?.setText(R.string.voice_ime_ready_hint)
            return
        }
        if (ic != null) {
            val before = ic.getTextBeforeCursor(2, 0)?.toString().orEmpty()
            val needsSpace = before.isNotEmpty() && !before.last().isWhitespace() &&
                before.last() !in charArrayOf('(', '[', '"')
            val toCommit = if (needsSpace) " $text" else text
            ic.commitText(toCommit, 1)
            ic.finishComposingText()
        }
        lastComposing = ""
        transcriptView?.text = text
    }

    override fun onError(message: String) {
        clearComposing()
        transcriptView?.text = message
    }
}
