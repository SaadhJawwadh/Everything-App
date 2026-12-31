import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/features/voice/services/tinyasr_transcript_assembler.dart';

void main() {
  group('TinyAsrTranscriptAssembler', () {
    test('assembles partial and commit events with smart punctuation spacing', () {
      final assembler = TinyAsrTranscriptAssembler();

      final p1 = assembler.applyEventsJson(jsonEncode([
        {
          'type': 'partial',
          'open': [
            {'text': 'Hello', 'start': 0.1, 'end': 0.4},
            {'text': 'world', 'start': 0.5, 'end': 0.8},
          ],
          'tail': [
            {'text': '...', 'join': true},
          ],
        }
      ]));
      expect(p1.committedText, '');
      expect(p1.partialText, 'Hello world...');
      expect(p1.fullText, 'Hello world...');

      final c1 = assembler.applyEventsJson(jsonEncode([
        {
          'type': 'commit',
          'words': [
            {'text': 'Hello'},
            {'text': ',', 'join': true},
            {'text': 'world'},
            {'text': '!'},
          ],
        },
        {'type': 'eou', 'at': 1.2, 'p': 0.94},
      ]));
      expect(c1.committedText, 'Hello, world!');
      expect(c1.partialText, '');
      expect(c1.isFinalTurn, isTrue);
    });

    test('handles replace events from tinypar paragraph re-formatting', () {
      final assembler = TinyAsrTranscriptAssembler();
      assembler.applyEventsJson(jsonEncode([
        {
          'type': 'commit',
          'words': [
            {'text': 'First'},
            {'text': 'sentence.'},
          ],
        }
      ]));

      final replaced = assembler.applyEventsJson(jsonEncode([
        {
          'type': 'replace',
          'words': [
            {'text': 'First'},
            {'text': 'sentence.'},
            {'text': '\n\n', 'join': true},
            {'text': 'Second'},
            {'text': 'paragraph.'},
          ],
        }
      ]));
      expect(replaced.fullText, 'First sentence.\n\nSecond paragraph.');
    });

    test('joins CJK characters without spaces when join=true', () {
      final assembler = TinyAsrTranscriptAssembler();
      final snap = assembler.applyEventsJson(jsonEncode([
        {
          'type': 'commit',
          'words': [
            {'text': '你'},
            {'text': '好', 'join': true},
            {'text': '世', 'join': true},
            {'text': '界', 'join': true},
            {'text': '。', 'join': true},
          ],
        }
      ]));
      expect(snap.fullText, '你好世界。');
    });
  });
}
