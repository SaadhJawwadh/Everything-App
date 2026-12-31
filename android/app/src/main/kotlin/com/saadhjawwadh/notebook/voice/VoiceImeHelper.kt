package com.saadhjawwadh.notebook.voice

import android.text.InputType
import android.view.inputmethod.EditorInfo

/**
 * Pure-Kotlin helpers for [EverythingVoiceImeService] kept free of Android View
 * dependencies so enter-key routing, spacing, and preview truncation can be
 * covered by plain JVM unit tests.
 */
object VoiceImeHelper {
    sealed class EnterBehavior {
        data object Newline : EnterBehavior()
        data class EditorAction(val actionId: Int) : EnterBehavior()
    }

    private val LEADING_PUNCT_CHARS = setOf(
        '.', ',', '!', '?', ';', ':', ')', ']', '}', '»', '%',
        '。', '？', '！', '，', '、', '；', '：'
    )

    private val NO_SPACE_AFTER_CHARS = setOf(
        '(', '[', '{', '"', '«', '/'
    )

    /**
     * Resolves whether the Enter/Action key should insert a newline or invoke
     * `InputConnection.performEditorAction(actionId)`.
     *
     * On Android, `performEditorAction()` returns `true` whenever IPC succeeds—
     * even for `IME_ACTION_NONE`/`UNSPECIFIED` or when `IME_FLAG_NO_ENTER_ACTION`
     * is set—so callers must resolve this explicitly instead of falling back on
     * a `false` return value.
     */
    fun resolveEnterAction(
        imeOptions: Int,
        inputType: Int,
        forceNewline: Boolean = false
    ): EnterBehavior {
        if (forceNewline) return EnterBehavior.Newline

        val action = imeOptions and EditorInfo.IME_MASK_ACTION
        val noEnterAction = (imeOptions and EditorInfo.IME_FLAG_NO_ENTER_ACTION) != 0
        val isMultiLine = (inputType and InputType.TYPE_TEXT_FLAG_MULTI_LINE) != 0

        if (noEnterAction) return EnterBehavior.Newline
        if (action == EditorInfo.IME_ACTION_NONE || action == EditorInfo.IME_ACTION_UNSPECIFIED) {
            return EnterBehavior.Newline
        }

        return if (isMultiLine) {
            when (action) {
                EditorInfo.IME_ACTION_SEND,
                EditorInfo.IME_ACTION_SEARCH,
                EditorInfo.IME_ACTION_GO -> EnterBehavior.EditorAction(action)
                else -> EnterBehavior.Newline
            }
        } else {
            when (action) {
                EditorInfo.IME_ACTION_GO,
                EditorInfo.IME_ACTION_SEARCH,
                EditorInfo.IME_ACTION_SEND,
                EditorInfo.IME_ACTION_NEXT,
                EditorInfo.IME_ACTION_DONE,
                EditorInfo.IME_ACTION_PREVIOUS -> EnterBehavior.EditorAction(action)
                else -> EnterBehavior.Newline
            }
        }
    }

    fun resolveEnterContentDescription(behavior: EnterBehavior): String = when (behavior) {
        EnterBehavior.Newline -> "New line"
        is EnterBehavior.EditorAction -> when (behavior.actionId) {
            EditorInfo.IME_ACTION_SEND -> "Send"
            EditorInfo.IME_ACTION_SEARCH -> "Search"
            EditorInfo.IME_ACTION_GO -> "Go"
            EditorInfo.IME_ACTION_NEXT -> "Next"
            EditorInfo.IME_ACTION_DONE -> "Done"
            EditorInfo.IME_ACTION_PREVIOUS -> "Previous"
            else -> "New line"
        }
    }

    /**
     * Formats final transcript text for a single `commitText()` call, adding a
     * leading space only when the cursor follows non-whitespace text (excluding
     * opening delimiters) and the transcript does not start with punctuation.
     */
    fun formatCommitText(beforeCursor: String, transcript: String): String {
        val trimmed = transcript.trim()
        if (trimmed.isEmpty()) return ""
        if (beforeCursor.isEmpty()) return trimmed

        val prev = beforeCursor.last()
        val first = trimmed.first()
        val needsSpace = !prev.isWhitespace() &&
            prev !in NO_SPACE_AFTER_CHARS &&
            first !in LEADING_PUNCT_CHARS
        return if (needsSpace) " $trimmed" else trimmed
    }

    /**
     * Truncates long live transcripts from the start so the latest spoken words
     * stay visible inside the compact keyboard preview box.
     */
    fun formatPreviewTail(text: String, maxChars: Int = 160): String {
        val trimmed = text.trim()
        if (maxChars <= 1 || trimmed.length <= maxChars) return trimmed
        return "…${trimmed.takeLast(maxChars - 1).trimStart()}"
    }
}
