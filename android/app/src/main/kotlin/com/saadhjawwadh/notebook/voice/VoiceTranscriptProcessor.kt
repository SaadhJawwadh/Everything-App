package com.saadhjawwadh.notebook.voice

import org.json.JSONArray
import org.json.JSONObject

data class TranscriptWord(
    val text: String,
    val join: Boolean = false
)

data class TranscriptSnapshot(
    val committedText: String,
    val partialText: String,
    val fullText: String
)

/**
 * Kotlin mirror of Dart's `TinyAsrTranscriptAssembler` plus optional
 * Wispr Flow-style hesitation filler cleanup and sentence polishing.
 */
class VoiceTranscriptProcessor {
    private val committed = mutableListOf<TranscriptWord>()
    private var partialOpen = emptyList<TranscriptWord>()
    private var partialTail = emptyList<TranscriptWord>()

    fun reset() {
        committed.clear()
        partialOpen = emptyList()
        partialTail = emptyList()
    }

    fun applyEventsJson(rawJson: String?): TranscriptSnapshot {
        if (rawJson.isNullOrBlank()) return snapshot()
        try {
            val arr = JSONArray(rawJson)
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                when (obj.optString("type")) {
                    "commit" -> {
                        committed.addAll(parseWords(obj.optJSONArray("words")))
                        partialOpen = emptyList()
                        partialTail = emptyList()
                    }
                    "replace" -> {
                        committed.clear()
                        committed.addAll(parseWords(obj.optJSONArray("words")))
                        partialOpen = emptyList()
                        partialTail = emptyList()
                    }
                    "partial" -> {
                        partialOpen = parseWords(obj.optJSONArray("open"))
                        partialTail = parseWords(obj.optJSONArray("tail"))
                    }
                }
            }
        } catch (_: Exception) {
        }
        return snapshot()
    }

    fun snapshot(): TranscriptSnapshot {
        val committedStr = joinWords(committed)
        val partialWords = partialOpen + partialTail
        val partialStr = joinWords(partialWords)
        val fullStr = joinWords(committed + partialWords)
        return TranscriptSnapshot(committedStr, partialStr, fullStr)
    }

    private fun parseWords(arr: JSONArray?): List<TranscriptWord> {
        if (arr == null) return emptyList()
        val out = mutableListOf<TranscriptWord>()
        for (i in 0 until arr.length()) {
            val obj: JSONObject = arr.optJSONObject(i) ?: continue
            val text = obj.optString("text", "")
            val join = obj.optBoolean("join", false)
            if (text.isNotEmpty()) {
                out.add(TranscriptWord(text, join))
            }
        }
        return out
    }

    companion object {
        private val LEADING_PUNCT = Regex("^[.,!?;:%\\)\\]}»。？！，、；：]")
        private val FILLER_WORDS = Regex("(?i)(^|[ \\t\\n])(?:um+|uh+|er+|ah+|hmm+)(?=[,.!?;:\\s]|$)")
        private val DUP_SHORT_WORD = Regex("(?i)\\b(the|a|an|to|and|i|is|it)\\s+\\1\\b")
        private val MULTI_SPACES = Regex("[ \\t]{2,}")
        private val SPACE_BEFORE_PUNCT = Regex("[ \\t]+([.,!?;:])")
        private val DOUBLE_COMMA = Regex(",[ \\t]*,+")
        private val SENTENCE_CAP = Regex("(^|[.!?]\\s+|\\n+)([a-z])")

        fun joinWords(words: List<TranscriptWord>): String {
            if (words.isEmpty()) return ""
            val sb = StringBuilder()
            var prev = ""
            for (word in words) {
                val token = word.text
                if (token.isEmpty()) continue
                val wsOnly = token.isBlank()
                if (sb.isEmpty()) {
                    if (!wsOnly) {
                        sb.append(token)
                        prev = token
                    }
                    continue
                }
                if (wsOnly || word.join) {
                    sb.append(token)
                    prev = token
                    continue
                }
                val prevNewline = prev.endsWith("\n")
                val prevOpen = prev.endsWith("(") || prev.endsWith("[") || prev.endsWith("\"") || prev.endsWith("«")
                val startsPunct = LEADING_PUNCT.containsMatchIn(token)
                if (!prevNewline && !prevOpen && !startsPunct) {
                    sb.append(' ')
                }
                sb.append(token)
                prev = token
            }
            return sb.toString().trim()
        }

        fun polishTranscript(raw: String, removeFillers: Boolean): String {
            var text = raw.trim()
            if (text.isEmpty()) return ""
            if (!removeFillers) return text

            text = text.replace(FILLER_WORDS, "$1")
            text = text.replace(DUP_SHORT_WORD, "$1")
            text = text.replace(DOUBLE_COMMA, ",")
            text = text.replace(SPACE_BEFORE_PUNCT, "$1")
            text = text.replace(MULTI_SPACES, " ")
            text = text.replace(Regex("(?m)^[ \\t]+|[ \\t]+$"), "")
            text = text.trim().trimStart(',').trim()
            text = SENTENCE_CAP.replace(text) { m ->
                m.groupValues[1] + m.groupValues[2].uppercase()
            }
            return text
        }
    }
}
