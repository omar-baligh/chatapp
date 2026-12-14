import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';

class CallRingtoneService {
  static const String _assetPath =
      'audio/dragon-studio-phone-ringing-382734.mp3';

  final AudioPlayer _player = AudioPlayer();
  int _requestId = 0;
  bool _disposed = false;
  bool _ringing = false;
  bool _webUnlocked = false;
  Future<void>? _webPreparation;

  Future<void> start() async {
    if (_disposed) return;
    if (kIsWeb) await prepareForWeb();
    final requestId = ++_requestId;
    _ringing = true;
    await _player.stop();
    if (_disposed || requestId != _requestId) return;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.notificationRingtone,
            audioFocus: AndroidAudioFocus.gainTransient,
          ),
        ),
      );
    }
    if (_disposed || requestId != _requestId) return;
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.setVolume(0.8);
    if (_disposed || requestId != _requestId) return;
    await _player.play(AssetSource(_assetPath));
  }

  Future<void> prepareForWeb() {
    if (!kIsWeb || _disposed) return Future<void>.value();
    return _webPreparation ??= _prepareWebPlayer();
  }

  Future<void> _prepareWebPlayer() async {
    await _player.setVolume(0);
    await _player.setSource(AssetSource(_assetPath));
  }

  Future<void> unlockForWeb() async {
    if (!kIsWeb || _disposed || _webUnlocked) return;
    await prepareForWeb();
    await _player.resume();
    if (!_ringing) await _player.stop();
    await _player.setVolume(0.8);
    _webUnlocked = true;
  }

  Future<void> stop() async {
    if (_disposed) return;
    _requestId++;
    _ringing = false;
    await _player.stop();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _requestId++;
    _ringing = false;
    await _player.stop();
    await _player.dispose();
  }
}
