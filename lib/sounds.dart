import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Names match the files in android/app/src/main/res/raw.
enum Sound { place, draw, home, deal, win }

/// Plays sound effects through Android's own player. Other platforms are
/// silent.
class SoundPlayer {
  const SoundPlayer();

  static const _channel = MethodChannel('cardgame/sounds');

  void play(Sound sound) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    unawaited(
      _channel.invokeMethod<void>('play', sound.name).catchError((
        Object error,
      ) {
        debugPrint('Could not play a sound: $error');
      }),
    );
  }
}
