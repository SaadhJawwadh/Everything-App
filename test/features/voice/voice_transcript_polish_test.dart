import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/features/voice/services/voice_transcript_polish.dart';

void main() {
  group('VoiceTranscriptPolish', () {
    test('removes hesitation fillers, collapses duplicate words, and fixes spacing', () {
      final result = VoiceTranscriptPolish.polish(
        'um hello , uh I I went to the the store hmm and bought milk .',
        removeFillers: true,
      );
      expect(result, 'Hello, I went to the store and bought milk.');
    });

    test('preserves raw text when filler cleanup is disabled', () {
      final result = VoiceTranscriptPolish.polish(
        'um hello uh world',
        removeFillers: false,
      );
      expect(result, 'um hello uh world');
    });

    test('capitalizes sentence starts after punctuation and newlines', () {
      final result = VoiceTranscriptPolish.polish(
        'first line. second line!\nthird line',
        removeFillers: true,
      );
      expect(result, 'First line. Second line!\nThird line');
    });

    test('keeps Tamil and Unicode text intact without mangling', () {
      final result = VoiceTranscriptPolish.polish(
        'வணக்கம், இது ஒரு சோதனை.',
        removeFillers: true,
      );
      expect(result, 'வணக்கம், இது ஒரு சோதனை.');
    });

    test('preserves paragraph breaks when removing filler words', () {
      final result = VoiceTranscriptPolish.polish(
        'first line.\n\nuh second line',
        removeFillers: true,
      );
      expect(result, 'First line.\n\nSecond line');
    });
  });
}
