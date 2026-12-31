package com.saadhjawwadh.notebook.voice

import android.text.InputType
import android.view.inputmethod.EditorInfo
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class VoiceImeHelperTest {

    private val multiLineType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE
    private val singleLineType = InputType.TYPE_CLASS_TEXT

    @Test
    fun resolveEnterAction_multilineDefaultsToNewline() {
        val actions = listOf(
            EditorInfo.IME_ACTION_NONE,
            EditorInfo.IME_ACTION_UNSPECIFIED,
            EditorInfo.IME_ACTION_DONE,
            EditorInfo.IME_ACTION_NEXT,
            EditorInfo.IME_ACTION_PREVIOUS
        )
        for (action in actions) {
            assertEquals(
                VoiceImeHelper.EnterBehavior.Newline,
                VoiceImeHelper.resolveEnterAction(action, multiLineType)
            )
        }
    }

    @Test
    fun resolveEnterAction_multilineNoEnterFlagForcesNewlineEvenWithSend() {
        val imeOptions = EditorInfo.IME_ACTION_SEND or EditorInfo.IME_FLAG_NO_ENTER_ACTION
        assertEquals(
            VoiceImeHelper.EnterBehavior.Newline,
            VoiceImeHelper.resolveEnterAction(imeOptions, multiLineType)
        )
    }

    @Test
    fun resolveEnterAction_multilineAllowsExplicitSendSearchGo() {
        for (action in listOf(
            EditorInfo.IME_ACTION_SEND,
            EditorInfo.IME_ACTION_SEARCH,
            EditorInfo.IME_ACTION_GO
        )) {
            assertEquals(
                VoiceImeHelper.EnterBehavior.EditorAction(action),
                VoiceImeHelper.resolveEnterAction(action, multiLineType)
            )
        }
    }

    @Test
    fun resolveEnterAction_singleLineInvokesActionsUnlessNoEnterFlag() {
        for (action in listOf(
            EditorInfo.IME_ACTION_GO,
            EditorInfo.IME_ACTION_SEARCH,
            EditorInfo.IME_ACTION_SEND,
            EditorInfo.IME_ACTION_NEXT,
            EditorInfo.IME_ACTION_DONE,
            EditorInfo.IME_ACTION_PREVIOUS
        )) {
            assertEquals(
                VoiceImeHelper.EnterBehavior.EditorAction(action),
                VoiceImeHelper.resolveEnterAction(action, singleLineType)
            )
        }
        assertEquals(
            VoiceImeHelper.EnterBehavior.Newline,
            VoiceImeHelper.resolveEnterAction(
                EditorInfo.IME_ACTION_DONE or EditorInfo.IME_FLAG_NO_ENTER_ACTION,
                singleLineType
            )
        )
    }

    @Test
    fun resolveEnterAction_forceNewlineAlwaysReturnsNewline() {
        assertEquals(
            VoiceImeHelper.EnterBehavior.Newline,
            VoiceImeHelper.resolveEnterAction(
                EditorInfo.IME_ACTION_SEND,
                singleLineType,
                forceNewline = true
            )
        )
        assertEquals(
            VoiceImeHelper.EnterBehavior.Newline,
            VoiceImeHelper.resolveEnterAction(
                EditorInfo.IME_ACTION_SEND,
                multiLineType,
                forceNewline = true
            )
        )
    }

    @Test
    fun formatCommitText_handlesSpacingAndPunctuation() {
        assertEquals("Hello.", VoiceImeHelper.formatCommitText("", "Hello."))
        assertEquals("Hello.", VoiceImeHelper.formatCommitText("line\n", "Hello."))
        assertEquals("Hello.", VoiceImeHelper.formatCommitText("hi ", "Hello."))
        assertEquals("Hello.", VoiceImeHelper.formatCommitText("(", "Hello."))
        assertEquals(" Hello.", VoiceImeHelper.formatCommitText("world", "Hello."))
        assertEquals(", right", VoiceImeHelper.formatCommitText("world", ", right"))
        assertEquals("", VoiceImeHelper.formatCommitText("world", "   "))
    }

    @Test
    fun formatPreviewTail_keepsShortAndTruncatesLongFromStart() {
        assertEquals("short text", VoiceImeHelper.formatPreviewTail("  short text  "))
        val long = "a".repeat(200) + " tail"
        val preview = VoiceImeHelper.formatPreviewTail(long, maxChars = 160)
        assertTrue(preview.startsWith("…"))
        assertTrue(preview.endsWith("tail"))
        assertTrue(preview.length <= 160)
    }

    @Test
    fun transcriptProcessor_preservesParagraphBreaksAndResetsCleanly() {
        val polished = VoiceTranscriptProcessor.polishTranscript(
            "first line.\n\nuh second line",
            removeFillers = true
        )
        assertEquals("First line.\n\nSecond line", polished)

        val joined = VoiceTranscriptProcessor.joinWords(
            listOf(
                TranscriptWord("Hello"),
                TranscriptWord("\n\n", join = true),
                TranscriptWord("World")
            )
        )
        assertEquals("Hello\n\nWorld", joined)

        val processor = VoiceTranscriptProcessor()
        processor.reset()
        assertEquals("", processor.snapshot().fullText)
    }
}
