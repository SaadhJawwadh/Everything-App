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

    private enum class PostFinalizeAction {
        ENTER_OR_ACTION,
        FORCE_NEWLINE
    }

    private var controller: NativeVoiceSessionController? = null
    private var rootView: View? = null
    private var transcriptView: TextView? = null
    private var langPill: TextView? = null
    private var setupBtn: TextView? = null
    private var levelBar: ProgressBar? = null
    private var micButton: View? = null
    private var micLabel: TextView? = null
    private var sendBtn: ImageButton? = null
    private var isPasswordField: Boolean = false
    private var liveTranscript: String = ""
    private var pendingPostFinalizeAction: PostFinalizeAction? = null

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
        sendBtn = view.findViewById(R.id.ime_btn_send)

        langPill?.setOnClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
            val next = VoiceNativeStore.cycleLanguage(this)
            langPill?.text = VoiceNativeStore.formatLanguagePill(this, next)
            if (controller?.isActive() == true) {
                cancelActiveDictation()
                controller?.start(next)
            }
        }

        setupBtn?.setOnClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
            if (controller?.isActive() == true) {
                cancelActiveDictation()
                refreshHeaderAndStatus()
            } else {
                openVoiceSettings()
            }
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
            handleBackspaceTap()
        }
        backspaceBtn?.setOnLongClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
            handleBackspaceLongPress()
            true
        }

        sendBtn?.setOnClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
            handleEnterKey(forceNewline = false)
        }
        sendBtn?.setOnLongClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
            handleEnterKey(forceNewline = true)
            true
        }

        refreshHeaderAndStatus()
        return view
    }

    override fun onStartInputView(info: EditorInfo?, restarting: Boolean) {
        super.onStartInputView(info, restarting)
        isPasswordField = isPasswordInput(info)
        if (!restarting || isPasswordField) {
            cancelActiveDictation()
        }
        val behavior = VoiceImeHelper.resolveEnterAction(info?.imeOptions ?: 0, info?.inputType ?: 0)
        sendBtn?.contentDescription = VoiceImeHelper.resolveEnterContentDescription(behavior)
        if (!restarting || controller?.isActive() != true) {
            refreshHeaderAndStatus()
        }
    }

    override fun onFinishInputView(finishingInput: Boolean) {
        super.onFinishInputView(finishingInput)
        cancelActiveDictation()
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
        if (ctrl.isFinalizing()) return
        if (ctrl.isActive()) {
            ctrl.stopAndFinalize()
        } else {
            pendingPostFinalizeAction = null
            liveTranscript = ""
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
        cancelActiveDictation()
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

    private fun handleBackspaceTap() {
        if (controller?.isActive() == true) {
            val hadLiveText = liveTranscript.isNotBlank()
            cancelActiveDictation()
            if (hadLiveText) {
                transcriptView?.text = "Dictation cleared."
                return
            }
        }
        val ic = currentInputConnection ?: return
        val selected = ic.getSelectedText(0)
        if (!selected.isNullOrEmpty()) {
            ic.commitText("", 1)
            return
        }
        ic.finishComposingText()
        ic.deleteSurroundingText(1, 0)
    }

    private fun handleBackspaceLongPress() {
        if (controller?.isActive() == true) {
            val hadLiveText = liveTranscript.isNotBlank()
            cancelActiveDictation()
            if (hadLiveText) {
                transcriptView?.text = "Dictation cleared."
                return
            }
        }
        val ic = currentInputConnection ?: return
        val selected = ic.getSelectedText(0)
        if (!selected.isNullOrEmpty()) {
            ic.commitText("", 1)
            return
        }
        ic.finishComposingText()
        val before = ic.getTextBeforeCursor(40, 0)?.toString() ?: return
        if (before.isEmpty()) return
        val trimmed = before.trimEnd()
        val lastSpace = trimmed.lastIndexOfAny(charArrayOf(' ', '\n', '\t'))
        val deleteCount = if (lastSpace >= 0) before.length - lastSpace - 1 else before.length
        if (deleteCount > 0) {
            ic.deleteSurroundingText(deleteCount, 0)
        }
    }

    private fun handleEnterKey(forceNewline: Boolean) {
        val ctrl = controller
        if (ctrl != null && ctrl.isActive()) {
            pendingPostFinalizeAction = if (forceNewline) {
                PostFinalizeAction.FORCE_NEWLINE
            } else {
                PostFinalizeAction.ENTER_OR_ACTION
            }
            if (!ctrl.isFinalizing()) {
                ctrl.stopAndFinalize()
            }
            return
        }
        executeEnterAction(forceNewline)
    }

    private fun executeEnterAction(forceNewline: Boolean) {
        val ic = currentInputConnection ?: return
        ic.finishComposingText()
        val info = currentInputEditorInfo
        val behavior = VoiceImeHelper.resolveEnterAction(
            imeOptions = info?.imeOptions ?: 0,
            inputType = info?.inputType ?: 0,
            forceNewline = forceNewline
        )
        when (behavior) {
            VoiceImeHelper.EnterBehavior.Newline -> ic.commitText("\n", 1)
            is VoiceImeHelper.EnterBehavior.EditorAction -> {
                if (!ic.performEditorAction(behavior.actionId)) {
                    ic.commitText("\n", 1)
                }
            }
        }
    }

    private fun cancelActiveDictation() {
        pendingPostFinalizeAction = null
        liveTranscript = ""
        if (controller?.isActive() == true) {
            controller?.cancel()
        }
    }

    override fun onStateChanged(state: NativeVoiceSessionController.State) {
        when (state) {
            NativeVoiceSessionController.State.LOADING -> {
                transcriptView?.text = "Loading offline voice model..."
                micLabel?.setText(R.string.voice_ime_stop)
                setupBtn?.text = "Cancel"
                micButton?.alpha = 1.0f
            }
            NativeVoiceSessionController.State.LISTENING -> {
                if (liveTranscript.isEmpty()) {
                    transcriptView?.setText(R.string.voice_ime_listening)
                }
                micLabel?.setText(R.string.voice_ime_stop)
                setupBtn?.text = "Cancel"
                micButton?.alpha = 1.0f
            }
            NativeVoiceSessionController.State.FINALIZING -> {
                transcriptView?.text = "Polishing..."
                levelBar?.progress = 0
                setupBtn?.setText(R.string.voice_ime_setup)
                micButton?.alpha = 0.7f
            }
            NativeVoiceSessionController.State.IDLE -> {
                micLabel?.setText(R.string.voice_ime_tap_speak)
                levelBar?.progress = 0
                setupBtn?.setText(R.string.voice_ime_setup)
                micButton?.alpha = if (!isPasswordField && VoiceNativeStore.hasRequiredModels(this) && hasMicPermission()) 1.0f else 0.55f
            }
            NativeVoiceSessionController.State.ERROR -> {
                micLabel?.setText(R.string.voice_ime_tap_speak)
                levelBar?.progress = 0
                setupBtn?.setText(R.string.voice_ime_setup)
                micButton?.alpha = 1.0f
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
        if (controller?.getState() != NativeVoiceSessionController.State.LISTENING) return
        if (text.isBlank()) return
        liveTranscript = text
        transcriptView?.text = VoiceImeHelper.formatPreviewTail(text)
    }

    override fun onFinalTranscript(text: String) {
        val ic = currentInputConnection
        val queuedAction = pendingPostFinalizeAction
        pendingPostFinalizeAction = null
        liveTranscript = ""

        if (text.isNotBlank()) {
            if (ic != null) {
                ic.finishComposingText()
                val before = ic.getTextBeforeCursor(2, 0)?.toString().orEmpty()
                val toCommit = VoiceImeHelper.formatCommitText(before, text)
                if (toCommit.isNotEmpty()) {
                    ic.commitText(toCommit, 1)
                }
            }
            transcriptView?.text = VoiceImeHelper.formatPreviewTail(text)
        } else {
            transcriptView?.setText(R.string.voice_ime_ready_hint)
        }

        if (queuedAction != null) {
            executeEnterAction(forceNewline = queuedAction == PostFinalizeAction.FORCE_NEWLINE)
        }
    }

    override fun onError(message: String) {
        pendingPostFinalizeAction = null
        liveTranscript = ""
        transcriptView?.text = message
    }
}
