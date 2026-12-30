import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Tier 1 universal on-device semantic embedding service backed by
/// MediaPipe Tasks Text + Universal Sentence Encoder (.tflite) on Android.
class LiteRtService {
  static const MethodChannel _channel = MethodChannel('com.saadhjawwadh.notebook/litert');
  static const Duration _inferenceTimeout = Duration(milliseconds: 2500);
  static const Duration _supportTimeout = Duration(seconds: 2);

  LiteRtService._();
  static final LiteRtService instance = LiteRtService._();

  bool? _cachedSupport;

  Future<bool> isSupported() async {
    if (_cachedSupport != null) return _cachedSupport!;
    if (kIsWeb || !Platform.isAndroid) {
      _cachedSupport = false;
      return false;
    }
    try {
      final result = await _channel
          .invokeMethod<bool>('isSupported')
          .timeout(_supportTimeout);
      _cachedSupport = result ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      _cachedSupport = false;
    }
    return _cachedSupport!;
  }

  /// Scores [text] against each candidate in [labels] using cosine similarity.
  /// Returns an empty map on timeout, unsupported platform, or native error.
  Future<Map<String, double>> scoreLabels({
    required String text,
    required List<String> labels,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || labels.isEmpty) return {};
    if (!await isSupported()) return {};

    try {
      final raw = await _channel
          .invokeMapMethod<String, double>('scoreLabels', {
            'text': trimmed,
            'labels': labels,
          })
          .timeout(_inferenceTimeout);
      return raw ?? {};
    } catch (_) {
      return {};
    }
  }

  /// Returns the highest-scoring label if its score meets [minConfidence]
  /// (and optionally exceeds the runner-up by [minMargin]).
  Future<String?> classifyBestLabel({
    required String text,
    required List<String> labels,
    double minConfidence = 0.25,
    double minMargin = 0.02,
  }) async {
    final scores = await scoreLabels(text: text, labels: labels);
    if (scores.isEmpty) return null;

    final sorted = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final top = sorted.first;
    if (top.value < minConfidence) return null;
    if (sorted.length > 1 && (top.value - sorted[1].value) < minMargin) {
      return null;
    }
    return top.key;
  }

  /// Returns up to [maxResults] labels meeting [minConfidence], sorted descending.
  Future<List<String>> suggestTopLabels({
    required String text,
    required List<String> labels,
    int maxResults = 3,
    double minConfidence = 0.25,
  }) async {
    final scores = await scoreLabels(text: text, labels: labels);
    if (scores.isEmpty) return [];

    final sorted = scores.entries
        .where((e) => e.value >= minConfidence)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sorted.take(maxResults).map((e) => e.key).toList();
  }

  Future<void> clearLabelCache() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('clearLabelCache').timeout(_supportTimeout);
    } catch (_) {
      // Ignore cache clear failures
    }
  }

  /// Strips SMS/POS noise (payment-gateway prefixes, phone numbers, trailing
  /// city/country codes, corporate suffixes, trailing prepositions/separators)
  /// so both personal-history lookup and semantic embeddings operate on clean
  /// merchant names.
  static String normalizeMerchantText(String raw) {
    var cleaned = raw.trim();
    if (cleaned.isEmpty) return '';

    // Strip payment-gateway prefixes (e.g. PAYHERE*KEELLS, WEBXPAY*DIALOG)
    cleaned = cleaned.replaceFirst(
      RegExp(
        r'^(?:PAYHERE|WEBXPAY|DIRECTPAY|PAYCORP|IPG|RAZORPAY|SQ|TST|PP)\s*\*\s*',
        caseSensitive: false,
      ),
      '',
    );

    // Strip corporate suffixes like (PVT) LTD, PVT LTD, LIMITED, PLC, INC, LLC, CORP
    cleaned = cleaned.replaceAll(
      RegExp(
        r'\(?\s*PVT\s*\)?\s*(?:LTD\.?|LIMITED)|\bPVT\s+LTD\.?|\bLIMITED\b|\bPLC\b|\bINC\.?|\bLLC\b|\bCORP\.?\b',
        caseSensitive: false,
      ),
      ' ',
    );

    // Strip phone numbers or long numeric POS reference tokens (7-12 digits)
    cleaned = cleaned.replaceAll(RegExp(r'\b0\d{8,10}\b|\b\d{7,12}\b'), ' ');

    // Strip trailing prepositions left by truncated bank SMS templates (e.g. "PickMe Food ... for ")
    cleaned = cleaned.replaceAll(
      RegExp(r'\b(?:for|at|via|to|from)\s*$', caseSensitive: false),
      '',
    );

    // Collapse whitespace before suffix-only location cleanup
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();

    // Strip trailing Sri Lankan location/country tokens and mall/branch codes
    // only while keeping a non-empty merchant name (e.g. preserves "COLOMBO COFFEE HOUSE"
    // while cleaning "MR BAKERS COLOMBO-3 LK" -> "MR BAKERS" and
    // "CARGILLS FOOD CITY- MC COLOMBO 04 LK" -> "CARGILLS FOOD CITY").
    final trailingLocationRegex = RegExp(
      r'(?:[\s\-/,*]+(?:COLOMBO(?:[-\s]*\d{1,2})?|RATMALANA|DEHIWALA|NUGEGODA|MAHARAGAMA|RAJAGIRIYA|BATTARAMULLA|MORATUWA|KANDY|GALLE|NEGOMBO|JAFFNA|KURUNEGALA|WELLAWATTA|BAMBALAPITIYA|KOLLUPITIYA|WATTALA|MALABE|KOTTAWA|MOUNT\s+LAVINIA|SRI\s+LANKA|LKA?|MC))+$',
      caseSensitive: false,
    );
    final strippedTrailing = cleaned.replaceFirst(trailingLocationRegex, '').trim();
    if (strippedTrailing.length >= 2) {
      cleaned = strippedTrailing;
    }

    // Also strip trailing standalone separators / terminal suffixes like "*01", "- ", "/"
    cleaned = cleaned
        .replaceAll(RegExp(r'[\s\-/*]+\d{1,3}$'), '')
        .replaceAll(RegExp(r'[\s\-/*,:;]+$'), '')
        .replaceAll(RegExp(r'^[\s\-/*,:;]+'), '');

    // Collapse whitespace
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned;
  }
}
