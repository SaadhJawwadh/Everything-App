import 'dart:ffi' as ffi;
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/features/voice/services/tinyasr_ffi_bridge.dart';

void main() {
  test('host TinyASR native library loads and reports API version >= 10', () {
    final libPath = Platform.isMacOS
        ? 'build/native/libtinyasr_ffi.dylib'
        : 'build/native/libtinyasr_ffi.so';
    if (!File(libPath).existsSync()) {
      markTestSkipped('Host TinyASR library not built at $libPath');
      return;
    }

    TinyAsrFfiBridge.setLibraryPathForTesting(libPath);
    addTearDown(() => TinyAsrFfiBridge.setLibraryPathForTesting(null));

    expect(TinyAsrFfiBridge.isSupported, isTrue);
    final bridge = TinyAsrFfiBridge.open();
    expect(bridge.version(), greaterThanOrEqualTo(10));
    expect(bridge.pinBigCores(), inInclusiveRange(1, 4));
    expect(bridge.chunkMs(ffi.nullptr), 0);
    expect(bridge.modelLanguages(ffi.nullptr), isEmpty);
    bridge.freeModel(ffi.nullptr);
    bridge.freeSession(ffi.nullptr);
    bridge.freeLid(ffi.nullptr);
  });
}
