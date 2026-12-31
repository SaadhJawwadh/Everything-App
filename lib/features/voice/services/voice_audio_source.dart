import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class VoiceAudioFrame {
  final Uint8List float32PcmBytes;
  final double level;

  const VoiceAudioFrame({
    required this.float32PcmBytes,
    required this.level,
  });
}

abstract class VoiceAudioSource {
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Stream<VoiceAudioFrame> start();
  Future<void> stop();
}

/// Android native `AudioRecord` source streaming 16 kHz mono float32 PCM chunks.
class AndroidVoiceAudioSource implements VoiceAudioSource {
  static const MethodChannel _methodChannel =
      MethodChannel('com.saadhjawwadh.notebook/voice_audio');
  static const EventChannel _eventChannel =
      EventChannel('com.saadhjawwadh.notebook/voice_audio_stream');

  @override
  Future<bool> hasPermission() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    final status = await Permission.microphone.status;
    return status.isGranted;
  }

  @override
  Future<bool> requestPermission() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    final status = await Permission.microphone.request();
    return status.isGranted;
  }

  @override
  Stream<VoiceAudioFrame> start() {
    if (kIsWeb || !Platform.isAndroid) {
      return Stream.error(UnsupportedError('Voice audio capture is supported on Android.'));
    }
    return _eventChannel.receiveBroadcastStream().map((event) {
      final map = Map<Object?, Object?>.from(event as Map);
      final pcm = map['pcm'] as Uint8List? ?? Uint8List(0);
      final level = (map['level'] as num?)?.toDouble() ?? 0.0;
      return VoiceAudioFrame(
        float32PcmBytes: pcm,
        level: level.clamp(0.0, 1.0),
      );
    });
  }

  @override
  Future<void> stop() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _methodChannel.invokeMethod<bool>('stopCapture');
    } catch (_) {
      // Ignore stop errors if channel is already detached.
    }
  }
}
