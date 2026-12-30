import 'package:flutter/material.dart';

class CategoryConstants {
  static const String transport = 'Transport';
  static const String food = 'Food & Dining';
  static const String subscriptions = 'Subscriptions';
  static const String shopping = 'Shopping';
  static const String utilities = 'Utilities';
  static const String health = 'Health';
  static const String entertainment = 'Entertainment';
  static const String payments = 'Payments';
  static const String deposit = 'Deposit';
  static const String transfer = 'Transfer';
  static const String other = 'Other';

  static const List<String> all = [
    transport,
    food,
    subscriptions,
    shopping,
    utilities,
    health,
    entertainment,
    payments,
    deposit,
    transfer,
    other,
  ];

  static const Map<String, List<String>> keywords = {
    transport: [
      'pickme ride', 'pickme express', 'pickme flash', 'pickme', 'uber', 'uber trip', 'ola', 'taxi', 'cab',
      'kangaroo cabs', 'sltb', 'bus', 'train', 'tuk', 'fuel', 'petrol', 'ceypetco', 'lanka ioc', 'lankaioc',
      'city oil', 'filling station', 'service station', 'toll', 'parking', 'grab', 'highway', 'expressway'
    ],
    food: [
      'pickme food', 'pickme eats', 'uber eats', 'food delivery', 'kfc',
      'mcd', 'mcdonalds', 'burger king', 'pizza hut', 'taco bell', 'popeyes',
      'pizza', 'dominos', 'domino', 'café', 'cafe', 'coffee', 'barista', 'java lounge', 'coffee bean',
      'baskin robbins', 'perera and sons', 'caravan fresh', 'bakers', 'kitchen', 'catering',
      'restaurant', 'groceries', 'grocery', 'food', 'keells super', 'keells',
      'arpico', 'cargills food city', 'cargills', 'food city', 'foodcity', 'burger', 'noodles', 'rice', 'bakery', 'pastry',
      'icecream', 'sushi', 'biryani', 'kottu', 'supermarket', 'laugfs', 'laughfs', 'glomark', 'spar',
      'dining', 'hotel', 'bites', 'sweet'
    ],
    subscriptions: [
      'amazon prime', 'netflix', 'spotify', 'youtube', 'apple.com', 'apple', 'adobe',
      'canva', 'hulu', 'disney', 'microsoft', 'office365', 'chatgpt', 'claude', 'anthropic',
      'cursor', 'figma', 'notion', 'google one', 'google play', 'steam', 'playstation', 'xbox',
      'openai', 'icloud', 'subscription', 'patreon', 'github', 'starlink'
    ],
    shopping: [
      'online shopping', 'amazon', 'daraz', 'kapruka', 'ebay', 'aliexpress',
      'odel', 'nolimit', 'cool planet', 'fashion bug', 'kelly felder', 'singer', 'abans', 'damro',
      'softlogic', 'one galle face', 'bookshop', 'sarasavi', 'md gunasena', 'vijitha yapa',
      'fabric', 'clothing', 'fashion', 'shoes', 'apparel', 'mall', 'store',
      'hardware', 'united hardware', 'sns united', 'tools', 'earbuds', 'watch'
    ],
    utilities: [
      'mobile bill', 'phone bill', 'bill payment', 'electricity board', 'electricity', 'ceb', 'leco',
      'water board', 'water', 'nwsdb', 'slt mobitel', 'sltmobitel', 'peo tv', 'dialog tv', 'lanka bell',
      'dialog', 'airtel', 'mobitel', 'slt', 'hutch', 'broadband', 'internet', 'utility', 'recharge', 'topup', 'reload'
    ],
    health: [
      'lab test', 'pharmacy', 'healthguard', 'union chemists', 'osusala', 'hospital', 'doctor', 'medical',
      'nawaloka', 'asiri', 'lanka hospitals', 'durdans', 'hemas', 'hemase', 'dental', 'optical',
      'vision care', 'echannelling', 'doc990', 'channel', 'clinic', 'diagnostic', 'medicine', 'health'
    ],
    entertainment: [
      'cinema', 'cinemax', 'scope', 'movie', 'concert', 'event', 'ticket', 'pvr', 'savoy', 'majestic'
    ],
    payments: [
      'koko instalment', 'koko installment', 'instalment', 'installment',
      'emi', 'koko', 'loan', 'repayment', 'credit card', 'card payment',
      'hire purchase', 'mintpay', 'payzy', 'frimi', 'genie', 'helapay'
    ],
    deposit: [
      'crm deposit', 'cash deposit', 'deposit', 'credited', 'salary', 'income', 'inward remittance', 'interest', 'allowance'
    ],
    transfer: [
      'transfer to own account', 'transfer to own', 'self transfer', 'internal transfer',
      'to savings', 'from savings', 'credit card payment',
      'card payment settlement', 'settlement of card', 'transfer to self'
    ],
  };

  static const Map<String, Color> badgeColors = {
    transport: Color(0xFF5194B6),
    food: Color(0xFFD49339),
    subscriptions: Color(0xFF9E7BB5),
    shopping: Color(0xFFD9779B),
    utilities: Color(0xFF758596),
    health: Color(0xFF5A9E75),
    entertainment: Color(0xFFE06D53),
    payments: Color(0xFF917265),
    deposit: Color(0xFF146C32),
    transfer: Color(0xFF6B7280),
    other: Color(0xFF8E8E93),
  };
}
