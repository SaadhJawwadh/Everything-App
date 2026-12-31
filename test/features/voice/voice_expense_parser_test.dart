import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/features/voice/services/voice_expense_parser.dart';

void main() {
  group('VoiceExpenseParser', () {
    test('parses numeric expense with commas and merchant description', () {
      final draft = VoiceExpenseParser.parse(
        'Spent 1,500 rupees on lunch at Perera and Sons',
      );
      expect(draft.isExpense, isTrue);
      expect(draft.amount, 1500.0);
      expect(draft.description, 'Lunch at Perera and Sons');
      expect(draft.hasValidAmount, isTrue);
    });

    test('parses decimal expense with currency symbol', () {
      final draft = VoiceExpenseParser.parse('Paid \$45.50 for Uber ride');
      expect(draft.isExpense, isTrue);
      expect(draft.amount, 45.5);
      expect(draft.description, 'Uber ride');
    });

    test('parses spoken income phrase and marks as income', () {
      final draft = VoiceExpenseParser.parse('Received five thousand salary');
      expect(draft.isExpense, isFalse);
      expect(draft.amount, 5000.0);
      expect(draft.description.toLowerCase(), contains('salary'));
    });

    test('parses k-suffixed amounts', () {
      final draft = VoiceExpenseParser.parse('Paid 2.5k for groceries');
      expect(draft.isExpense, isTrue);
      expect(draft.amount, 2500.0);
      expect(draft.description, 'Groceries');
    });

    test('returns safe draft for empty input', () {
      final draft = VoiceExpenseParser.parse('   ');
      expect(draft.hasValidAmount, isFalse);
      expect(draft.description, '');
    });
  });
}
