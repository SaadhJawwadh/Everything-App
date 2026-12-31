/// Pure-Dart Wispr Flow-style transcript cleaner removing spoken hesitation
/// fillers, accidental short-word stutters, and normalizing spacing/capitalization.
class VoiceTranscriptPolish {
  VoiceTranscriptPolish._();

  static final RegExp _fillerWords = RegExp(
    r'(^|[ \t\n])(?:um+|uh+|er+|ah+|hmm+)(?=[,.!?;:\s]|$)',
    caseSensitive: false,
  );
  static final RegExp _dupShortWord = RegExp(
    r'\b(the|a|an|to|and|i|is|it)\s+\1\b',
    caseSensitive: false,
  );
  static final RegExp _multiSpaces = RegExp(r'[ \t]{2,}');
  static final RegExp _spaceBeforePunct = RegExp(r'[ \t]+([.,!?;:])');
  static final RegExp _doubleComma = RegExp(r',[ \t]*,+');
  static final RegExp _sentenceCap = RegExp(r'(^|[.!?]\s+|\n+)([a-z])');

  static String polish(String raw, {required bool removeFillers}) {
    var text = raw.trim();
    if (text.isEmpty || !removeFillers) return text;

    text = text.replaceAllMapped(_fillerWords, (m) => m.group(1)!);
    text = text.replaceAllMapped(_dupShortWord, (m) => m.group(1)!);
    text = text.replaceAll(_doubleComma, ',');
    text = text.replaceAllMapped(_spaceBeforePunct, (m) => m.group(1)!);
    text = text.replaceAll(_multiSpaces, ' ');
    text = text
        .split('\n')
        .map((line) => line.trim())
        .join('\n')
        .trim();
    while (text.startsWith(',')) {
      text = text.substring(1).trim();
    }
    text = text.replaceAllMapped(
      _sentenceCap,
      (m) => '${m.group(1)!}${m.group(2)!.toUpperCase()}',
    );
    return text;
  }
}
