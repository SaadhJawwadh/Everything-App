import 'dart:convert';

class VoiceTranscriptWord {
  final String text;
  final double? start;
  final double? end;
  final bool join;

  const VoiceTranscriptWord({
    required this.text,
    this.start,
    this.end,
    this.join = false,
  });

  factory VoiceTranscriptWord.fromJson(Map<String, dynamic> json) {
    return VoiceTranscriptWord(
      text: json['text'] as String? ?? '',
      start: (json['start'] as num?)?.toDouble(),
      end: (json['end'] as num?)?.toDouble(),
      join: json['join'] as bool? ?? false,
    );
  }
}

class VoiceTranscriptSnapshot {
  final String committedText;
  final String partialText;
  final String fullText;
  final bool isFinalTurn;

  const VoiceTranscriptSnapshot({
    required this.committedText,
    required this.partialText,
    required this.fullText,
    this.isFinalTurn = false,
  });
}

/// Assembles streaming TinyASR JSON event arrays into clean human-readable text.
///
/// Respects TinyASR's `join: true` flag (used for `\n`, `\n\n`, CJK characters,
/// and Khmer syllables) and handles `replace` events emitted when `tinypar`
/// re-formats committed paragraphs on `finish()`.
class TinyAsrTranscriptAssembler {
  final List<VoiceTranscriptWord> _committed = [];
  List<VoiceTranscriptWord> _partialOpen = const [];
  List<VoiceTranscriptWord> _partialTail = const [];
  bool _lastEouEnded = false;

  static final RegExp _leadingPunctuation = RegExp(r'^[.,!?;:%)\]}»。？！，、；：]');

  void reset() {
    _committed.clear();
    _partialOpen = const [];
    _partialTail = const [];
    _lastEouEnded = false;
  }

  VoiceTranscriptSnapshot applyEventsJson(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) {
      return snapshot();
    }

    final decoded = jsonDecode(rawJson);
    if (decoded is! List) {
      return snapshot();
    }

    for (final item in decoded) {
      if (item is! Map) continue;
      final type = item['type'] as String?;
      switch (type) {
        case 'commit':
          _committed.addAll(_parseWords(item['words']));
          _partialOpen = const [];
          _partialTail = const [];
          break;
        case 'replace':
          _committed
            ..clear()
            ..addAll(_parseWords(item['words']));
          _partialOpen = const [];
          _partialTail = const [];
          break;
        case 'partial':
          _partialOpen = _parseWords(item['open']);
          _partialTail = _parseWords(item['tail']);
          break;
        case 'eou':
          final p = (item['p'] as num?)?.toDouble() ?? 0.0;
          _lastEouEnded = p > 0.5;
          break;
      }
    }

    return snapshot();
  }

  VoiceTranscriptSnapshot snapshot() {
    final committedText = joinWords(_committed);
    final partialWords = <VoiceTranscriptWord>[
      ..._partialOpen,
      ..._partialTail,
    ];
    final partialText = joinWords(partialWords);
    final fullText = joinWords([
      ..._committed,
      ...partialWords,
    ]);

    return VoiceTranscriptSnapshot(
      committedText: committedText,
      partialText: partialText,
      fullText: fullText,
      isFinalTurn: _lastEouEnded,
    );
  }

  List<VoiceTranscriptWord> _parseWords(dynamic raw) {
    if (raw is! List) return const [];
    final out = <VoiceTranscriptWord>[];
    for (final w in raw) {
      if (w is Map<String, dynamic>) {
        out.add(VoiceTranscriptWord.fromJson(w));
      } else if (w is Map) {
        out.add(VoiceTranscriptWord.fromJson(Map<String, dynamic>.from(w)));
      }
    }
    return out;
  }

  static String joinWords(List<VoiceTranscriptWord> words) {
    if (words.isEmpty) return '';
    final buffer = StringBuffer();
    String prevText = '';

    for (final word in words) {
      final token = word.text;
      if (token.isEmpty) continue;

      final isWhitespaceOnly = token.trim().isEmpty;
      if (buffer.isEmpty) {
        if (!isWhitespaceOnly) {
          buffer.write(token);
          prevText = token;
        }
        continue;
      }

      if (isWhitespaceOnly || word.join) {
        buffer.write(token);
        prevText = token;
        continue;
      }

      final prevEndsWithNewline = prevText.endsWith('\n');
      final prevEndsWithOpen =
          prevText.endsWith('(') || prevText.endsWith('[') || prevText.endsWith('"') || prevText.endsWith('«');
      final startsWithPunct = _leadingPunctuation.hasMatch(token);

      if (!prevEndsWithNewline && !prevEndsWithOpen && !startsWithPunct) {
        buffer.write(' ');
      }
      buffer.write(token);
      prevText = token;
    }

    return buffer.toString().trim();
  }
}
