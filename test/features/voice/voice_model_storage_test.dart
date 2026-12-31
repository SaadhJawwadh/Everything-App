import 'dart:async';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:note_taking_app/features/voice/data/voice_model_catalog.dart';
import 'package:note_taking_app/features/voice/data/voice_model_storage.dart';

class _FakeHttpClient extends http.BaseClient {
  final List<int> bodyBytes;

  _FakeHttpClient(this.bodyBytes);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(
      Stream<List<int>>.value(bodyBytes),
      200,
      contentLength: bodyBytes.length,
    );
  }
}

void main() {
  late Directory tempDir;
  late VoiceModelStorage storage;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('voice_storage_test_');
    storage = VoiceModelStorage(overrideDir: tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('downloads, verifies SHA-256, extracts atomically, and deletes pack', () async {
    final payload = 'hello tinyasr offline'.codeUnits;
    final gzBytes = gzip.encode(payload);
    final digest = sha256.convert(gzBytes).toString();

    final pack = VoiceModelPack(
      id: kTinyParPackId,
      remoteFileName: 'tinypar.tpar.gz',
      localFileName: 'tinypar.tpar',
      compressedBytes: gzBytes.length,
      sha256: digest,
      kind: VoicePackKind.paragrapher,
    );

    final extracted = await storage.downloadPack(
      pack,
      client: _FakeHttpClient(gzBytes),
      overrideUrl: 'https://example.invalid/tinypar.tpar.gz',
    );

    expect(await extracted.exists(), isTrue);
    expect(await extracted.readAsBytes(), payload);
    expect(await storage.listInstalledPackIds(), contains(kTinyParPackId));
    expect(await storage.totalDiskUsageBytes(), payload.length);

    await storage.deletePack(kTinyParPackId);
    expect(await storage.listInstalledPackIds(), isEmpty);
  });

  test('rejects corrupted download on SHA-256 mismatch and cleans temp files', () async {
    final gzBytes = gzip.encode('tampered data'.codeUnits);
    final pack = VoiceModelPack(
      id: kTinyParPackId,
      remoteFileName: 'tinypar.tpar.gz',
      localFileName: 'tinypar.tpar',
      compressedBytes: gzBytes.length,
      sha256: '0' * 64,
      kind: VoicePackKind.paragrapher,
    );

    await expectLater(
      () => storage.downloadPack(
        pack,
        client: _FakeHttpClient(gzBytes),
        overrideUrl: 'https://example.invalid/tinypar.tpar.gz',
      ),
      throwsA(isA<VoiceModelIntegrityException>()),
    );

    expect(await tempDir.list().toList(), isEmpty);
  });

  test('supports cancellation cleanly without leaving partial files', () async {
    final gzBytes = gzip.encode('cancelled stream'.codeUnits);
    final pack = VoiceModelPack(
      id: kTinyParPackId,
      remoteFileName: 'tinypar.tpar.gz',
      localFileName: 'tinypar.tpar',
      compressedBytes: gzBytes.length,
      sha256: sha256.convert(gzBytes).toString(),
      kind: VoicePackKind.paragrapher,
    );

    await expectLater(
      () => storage.downloadPack(
        pack,
        client: _FakeHttpClient(gzBytes),
        overrideUrl: 'https://example.invalid/tinypar.tpar.gz',
        isCancelled: () => true,
      ),
      throwsA(isA<VoiceDownloadCancelledException>()),
    );

    expect(await tempDir.list().toList(), isEmpty);
  });
}
