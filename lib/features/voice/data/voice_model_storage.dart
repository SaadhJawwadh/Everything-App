import 'dart:async';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'voice_model_catalog.dart';

class VoiceModelIntegrityException implements Exception {
  final String packId;
  final String expectedSha256;
  final String actualSha256;

  VoiceModelIntegrityException({
    required this.packId,
    required this.expectedSha256,
    required this.actualSha256,
  });

  @override
  String toString() =>
      'Voice model "$packId" failed integrity check (expected $expectedSha256, got $actualSha256).';
}

class VoiceDownloadCancelledException implements Exception {
  const VoiceDownloadCancelledException();

  @override
  String toString() => 'Voice model download cancelled.';
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

/// Manages local on-demand storage for TinyASR model files inside
/// `ApplicationSupportDirectory/voice_models/` (excluded from backups/P2P sync).
class VoiceModelStorage {
  final Directory? _overrideDir;
  Directory? _cachedDir;

  VoiceModelStorage({Directory? overrideDir}) : _overrideDir = overrideDir;

  Future<Directory> getModelsDirectory() async {
    if (_overrideDir != null) {
      if (!await _overrideDir.exists()) {
        await _overrideDir.create(recursive: true);
      }
      return _overrideDir;
    }
    if (_cachedDir != null) return _cachedDir!;

    Directory base;
    try {
      base = await getApplicationSupportDirectory();
    } catch (_) {
      base = Directory.systemTemp;
    }
    final dir = Directory(p.join(base.path, 'voice_models'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cachedDir = dir;
    return dir;
  }

  Future<Set<String>> listInstalledPackIds() async {
    final dir = await getModelsDirectory();
    final installed = <String>{};
    for (final pack in VoiceModelCatalog.packs) {
      final file = File(p.join(dir.path, pack.localFileName));
      if (await file.exists()) {
        final len = await file.length();
        if (len > 0) {
          installed.add(pack.id);
        }
      }
    }
    return installed;
  }

  Future<String?> getPackFilePath(String packId) async {
    final pack = VoiceModelCatalog.packById(packId);
    if (pack == null) return null;
    final dir = await getModelsDirectory();
    final file = File(p.join(dir.path, pack.localFileName));
    if (await file.exists() && await file.length() > 0) {
      return file.path;
    }
    return null;
  }

  Future<int> packDiskUsageBytes(String packId) async {
    final pack = VoiceModelCatalog.packById(packId);
    if (pack == null) return 0;
    final dir = await getModelsDirectory();
    final file = File(p.join(dir.path, pack.localFileName));
    if (await file.exists()) {
      return file.length();
    }
    return 0;
  }

  Future<int> totalDiskUsageBytes() async {
    final dir = await getModelsDirectory();
    if (!await dir.exists()) return 0;
    var total = 0;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File) {
        total += await entity.length();
      }
    }
    return total;
  }

  Future<void> deletePack(String packId) async {
    final pack = VoiceModelCatalog.packById(packId);
    if (pack == null) return;
    final dir = await getModelsDirectory();
    final target = File(p.join(dir.path, pack.localFileName));
    if (await target.exists()) {
      await target.delete();
    }
  }

  Future<void> deleteAllPacks() async {
    final dir = await getModelsDirectory();
    if (!await dir.exists()) return;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File) {
        await entity.delete();
      }
    }
  }

  /// Downloads [pack], verifies its exact SHA-256 checksum on the `.gz` stream,
  /// and atomically decompresses it to disk so `tinyasr_load_file` can stream it.
  Future<File> downloadPack(
    VoiceModelPack pack, {
    http.Client? client,
    String? overrideUrl,
    void Function(int received, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final dir = await getModelsDirectory();
    final gzPartFile = File(p.join(dir.path, '${pack.remoteFileName}.part'));
    final tmpFile = File(p.join(dir.path, '${pack.localFileName}.tmp'));
    final finalFile = File(p.join(dir.path, pack.localFileName));

    final ownClient = client == null;
    final httpClient = client ?? http.Client();

    Future<void> cleanupTemps() async {
      if (await gzPartFile.exists()) {
        await gzPartFile.delete().catchError((_) => gzPartFile);
      }
      if (await tmpFile.exists()) {
        await tmpFile.delete().catchError((_) => tmpFile);
      }
    }

    try {
      await cleanupTemps();

      final request = http.Request('GET', Uri.parse(overrideUrl ?? pack.downloadUrl));
      final response = await httpClient.send(request);
      if (response.statusCode != 200) {
        throw HttpException(
          'Failed to download ${pack.remoteFileName} (HTTP ${response.statusCode}).',
        );
      }

      final totalBytes = (response.contentLength != null && response.contentLength! > 0)
          ? response.contentLength!
          : pack.compressedBytes;

      final digestSink = _DigestSink();
      final hasher = sha256.startChunkedConversion(digestSink);
      final gzSink = gzPartFile.openWrite();
      var receivedBytes = 0;

      try {
        await for (final chunk in response.stream) {
          if (isCancelled?.call() ?? false) {
            throw const VoiceDownloadCancelledException();
          }
          hasher.add(chunk);
          gzSink.add(chunk);
          receivedBytes += chunk.length;
          onProgress?.call(receivedBytes, totalBytes);
        }
        await gzSink.flush();
      } finally {
        await gzSink.close();
      }

      hasher.close();
      final actualHash = digestSink.value?.toString().toLowerCase() ?? '';
      final expectedHash = pack.sha256.toLowerCase();
      if (actualHash != expectedHash) {
        throw VoiceModelIntegrityException(
          packId: pack.id,
          expectedSha256: expectedHash,
          actualSha256: actualHash,
        );
      }

      if (isCancelled?.call() ?? false) {
        throw const VoiceDownloadCancelledException();
      }

      // Stream-gunzip into a temporary file then atomically rename.
      final outSink = tmpFile.openWrite();
      try {
        await for (final decoded in gzPartFile.openRead().transform(gzip.decoder)) {
          if (isCancelled?.call() ?? false) {
            throw const VoiceDownloadCancelledException();
          }
          outSink.add(decoded);
        }
        await outSink.flush();
      } finally {
        await outSink.close();
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await tmpFile.rename(finalFile.path);
      if (await gzPartFile.exists()) {
        await gzPartFile.delete().catchError((_) => gzPartFile);
      }
      return finalFile;
    } catch (_) {
      await cleanupTemps();
      rethrow;
    } finally {
      if (ownClient) {
        httpClient.close();
      }
    }
  }
}
