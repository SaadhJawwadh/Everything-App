import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/services/sync_crypto_service.dart';

void main() {
  group('SyncCryptoService Tests', () {
    final crypto = SyncCryptoService.instance;
    const testSecret = '482910';
    const testPayload = '{"id":"note_123","title":"Hello World","content":"Delta text"}';

    test('derives 256-bit key consistently from pair secret', () {
      final key1 = crypto.deriveKey(testSecret);
      final key2 = crypto.deriveKey(testSecret);
      expect(key1.bytes, equals(key2.bytes));
    });

    test('encrypts and decrypts payload correctly with same key', () {
      final encrypted = crypto.encryptPayload(testPayload, testSecret);
      expect(encrypted, isNotNull);
      expect(encrypted, isNot(equals(testPayload)));

      final decrypted = crypto.decryptPayload(encrypted!, testSecret);
      expect(decrypted, equals(testPayload));
    });

    test('returns null when decrypting with wrong key', () {
      final encrypted = crypto.encryptPayload(testPayload, testSecret);
      expect(encrypted, isNotNull);

      final decrypted = crypto.decryptPayload(encrypted!, '999999');
      expect(decrypted, isNull);
    });

    test('rejects ciphertext downgrade from v3 EtM to v2/v1 unauthenticated CBC by default', () {
      final encrypted = crypto.encryptPayload(testPayload, testSecret);
      expect(encrypted, isNotNull);
      final envelope = json.decode(utf8.decode(base64.decode(encrypted!))) as Map<String, dynamic>;
      envelope.remove('mac');

      envelope['v'] = 2;
      final downgradedV2 = base64.encode(utf8.encode(json.encode(envelope)));
      expect(crypto.decryptPayload(downgradedV2, testSecret), isNull);

      envelope['v'] = 1;
      final downgradedV1 = base64.encode(utf8.encode(json.encode(envelope)));
      expect(crypto.decryptPayload(downgradedV1, testSecret), isNull);

      // Explicitly allowing legacy unauthenticated mode still allows v2 migration
      envelope['v'] = 2;
      final allowedV2 = base64.encode(utf8.encode(json.encode(envelope)));
      expect(
        crypto.decryptPayload(allowedV2, testSecret, allowLegacyUnauthenticated: true),
        equals(testPayload),
      );
    });
  });
}
