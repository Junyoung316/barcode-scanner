import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 스캔 결과 소리·진동.
///
/// - 소리: 앱에 넣은 짧은 효과음(assets/sounds). 시스템 클릭음은 iOS/Android 설정에 따라
///   안 나는 경우가 많아서 직접 재생한다. 다른 앱의 음악은 끊지 않고 섞는다.
/// - 진동: 소리와 독립적으로, 소리보다 먼저 울린다.
class ScanFeedback {
  ScanFeedback._();
  static final instance = ScanFeedback._();

  final _ok = AudioPlayer(playerId: 'scan_ok');
  final _fail = AudioPlayer(playerId: 'scan_fail');
  Future<void>? _ready;

  Future<void> _init() => _ready ??= () async {
        // 현장 작업용: 무음 모드에서도 들리게, 다른 앱 소리와 섞어서 재생
        final ctx = AudioContextConfig(
          focus: AudioContextConfigFocus.mixWithOthers,
          respectSilence: false,
        ).build();
        await AudioPlayer.global.setAudioContext(ctx);
        for (final (player, file) in [(_ok, 'sounds/scan_ok.wav'), (_fail, 'sounds/scan_fail.wav')]) {
          await player.setAudioContext(ctx);
          await player.setReleaseMode(ReleaseMode.stop);
          await player.setSource(AssetSource(file));
        }
      }();

  /// 앱 시작 시 미리 불러 두면 첫 스캔 소리가 늦지 않다.
  Future<void> preload() async {
    try {
      await _init();
    } catch (e) {
      debugPrint('[feedback] preload failed: $e');
    }
  }

  Future<void> play({required bool ok, required bool sound, required bool vibrate}) async {
    if (vibrate) unawaited(_haptic(ok));
    if (!sound) return;
    try {
      await _init();
      final p = ok ? _ok : _fail;
      // 매번 소스를 지정해 처음부터 재생 (iOS 에서 stop→resume 이 무음으로 끝나는 경우가 있어서)
      await p.play(AssetSource(ok ? 'sounds/scan_ok.wav' : 'sounds/scan_fail.wav'), volume: 1.0);
      debugPrint('[feedback] played ${ok ? 'ok' : 'fail'} sound');
    } catch (e) {
      debugPrint('[feedback] sound failed: $e');
    }
  }

  Future<void> _haptic(bool ok) async {
    if (ok) {
      await HapticFeedback.heavyImpact();
    } else {
      await HapticFeedback.vibrate();
      await Future<void>.delayed(const Duration(milliseconds: 250));
      await HapticFeedback.vibrate();
    }
  }
}
