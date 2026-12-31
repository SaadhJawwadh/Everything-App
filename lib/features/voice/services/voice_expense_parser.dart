import '../../../data/transaction_category.dart';

class VoiceExpenseDraft {
  final double? amount;
  final bool isExpense;
  final String description;
  final String predictedCategory;
  final String rawTranscript;

  const VoiceExpenseDraft({
    required this.amount,
    required this.isExpense,
    required this.description,
    required this.predictedCategory,
    required this.rawTranscript,
  });

  bool get hasValidAmount => amount != null && amount! > 0;
}

/// Offline parser converting natural spoken expense/income phrases into a
/// structured [VoiceExpenseDraft].
class VoiceExpenseParser {
  VoiceExpenseParser._();

  static final RegExp _incomeHint = RegExp(
    r'\b(received|earned|got\s+paid|salary|income|deposit|deposited|refund|refunded|bonus|paid\s+me)\b',
    caseSensitive: false,
  );

  static final RegExp _expenseHint = RegExp(
    r'\b(spent|paid|bought|purchased|expense|bill|ordered|tipped|charged|cost)\b',
    caseSensitive: false,
  );

  static final RegExp _numericAmountRegex = RegExp(
    r'(?:rs\.?|lkr|inr|usd|eur|gbp|\$|€|£|₹|රු\.?)?\s*(\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)\s*(?:k|thousand)?\b',
    caseSensitive: false,
  );

  static final RegExp _leadingFiller = RegExp(
    r'^(?:i\s+)?(?:just\s+)?(?:spent|paid|bought|purchased|received|earned|got|deposited|added|record|log|add)\s+',
    caseSensitive: false,
  );

  static final RegExp _currencyNoise = RegExp(
    r'\b(?:rs\.?|lkr|inr|usd|eur|gbp|rupees?|dollars?|euros?|pounds?|bucks?|cents?)\b|[$€£₹]',
    caseSensitive: false,
  );

  static final RegExp _connectorNoise = RegExp(
    r'^(?:for|on|at|to|from|in|of|the|a|an)\s+',
    caseSensitive: false,
  );

  static const Map<String, int> _wordNumbers = {
    'zero': 0,
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'eleven': 11,
    'twelve': 12,
    'thirteen': 13,
    'fourteen': 14,
    'fifteen': 15,
    'sixteen': 16,
    'seventeen': 17,
    'eighteen': 18,
    'nineteen': 19,
    'twenty': 20,
    'thirty': 30,
    'forty': 40,
    'fifty': 50,
    'sixty': 60,
    'seventy': 70,
    'eighty': 80,
    'ninety': 90,
  };

  static const Map<String, int> _multipliers = {
    'hundred': 100,
    'thousand': 1000,
    'lakh': 100000,
    'million': 1000000,
  };

  static VoiceExpenseDraft parse(String transcript) {
    final cleanedRaw = transcript.trim();
    if (cleanedRaw.isEmpty) {
      return const VoiceExpenseDraft(
        amount: null,
        isExpense: true,
        description: '',
        predictedCategory: TransactionCategory.other,
        rawTranscript: '',
      );
    }

    final isIncome = _incomeHint.hasMatch(cleanedRaw) && !_expenseHint.hasMatch(cleanedRaw);
    final isExpense = !isIncome;

    var working = cleanedRaw;
    double? amount;

    // 1. Numeric amount extraction (supports commas, decimals, "k", "thousand").
    final numMatch = _numericAmountRegex.firstMatch(working);
    if (numMatch != null) {
      final rawMatch = numMatch.group(0) ?? '';
      final numberPart = (numMatch.group(1) ?? '').replaceAll(',', '');
      final parsed = double.tryParse(numberPart);
      if (parsed != null && parsed > 0) {
        final lowerMatch = rawMatch.toLowerCase();
        if (lowerMatch.endsWith('k') || lowerMatch.endsWith('thousand')) {
          amount = parsed * 1000;
        } else {
          amount = parsed;
        }
        working = working.replaceRange(numMatch.start, numMatch.end, ' ');
      }
    }

    // 2. Spoken English number fallback ("fifteen hundred", "five thousand", "fifty").
    if (amount == null) {
      final spoken = _extractSpokenNumber(working);
      if (spoken != null) {
        amount = spoken.$1;
        working = working.replaceRange(spoken.$2, spoken.$3, ' ');
      }
    }

    // 3. Clean merchant / description text.
    var desc = working
        .replaceAll(_currencyNoise, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[.,!?;:\-–—]+|[.,!?;:\-–—]+$'), '')
        .trim();

    desc = desc.replaceFirst(_leadingFiller, '').trim();
    while (_connectorNoise.hasMatch(desc)) {
      desc = desc.replaceFirst(_connectorNoise, '').trim();
    }
    desc = desc.replaceAll(RegExp(r'\s+'), ' ').trim();

    if (desc.isNotEmpty) {
      desc = desc[0].toUpperCase() + desc.substring(1);
    }

    final predicted = desc.isNotEmpty
        ? TransactionCategory.fromDescriptionCached(desc)
        : (isIncome ? 'Deposit' : TransactionCategory.other);

    return VoiceExpenseDraft(
      amount: amount,
      isExpense: isExpense,
      description: desc,
      predictedCategory: predicted,
      rawTranscript: cleanedRaw,
    );
  }

  static (double, int, int)? _extractSpokenNumber(String input) {
    final tokenRegex = RegExp(r'[A-Za-z]+');
    final matches = tokenRegex.allMatches(input).toList();
    if (matches.isEmpty) return null;

    var startIdx = -1;
    var endIdx = -1;
    var total = 0;
    var current = 0;
    var sawNumber = false;

    for (var i = 0; i < matches.length; i++) {
      final word = matches[i].group(0)!.toLowerCase();
      if (word == 'and' && sawNumber) {
        continue;
      }
      final val = _wordNumbers[word];
      final mult = _multipliers[word];
      if (val != null) {
        if (!sawNumber) startIdx = matches[i].start;
        sawNumber = true;
        current += val;
        endIdx = matches[i].end;
      } else if (mult != null && sawNumber) {
        if (mult == 100) {
          current = (current == 0 ? 1 : current) * 100;
        } else {
          total += (current == 0 ? 1 : current) * mult;
          current = 0;
        }
        endIdx = matches[i].end;
      } else if (sawNumber) {
        break;
      }
    }

    final result = total + current;
    if (!sawNumber || result <= 0 || startIdx < 0 || endIdx <= startIdx) {
      return null;
    }
    return (result.toDouble(), startIdx, endIdx);
  }
}
