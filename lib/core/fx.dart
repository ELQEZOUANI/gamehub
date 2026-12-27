import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sound and haptic feedback, shared by every game.
class Fx {
  Fx._();

  static const _soundKey = 'sound_enabled';
  static const _hapticsKey = 'haptics_enabled';

  static bool sound = true;
  static bool haptics = true;
  static final Map<String, AudioPlayer> _players = {};

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    sound = prefs.getBool(_soundKey) ?? true;
    haptics = prefs.getBool(_hapticsKey) ?? true;
    try {
      // Ambient: follows the silent switch and does not stop the user's music.
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
          android: const AudioContextAndroid(
            audioFocus: AndroidAudioFocus.none,
            usageType: AndroidUsageType.game,
            contentType: AndroidContentType.sonification,
          ),
        ),
      );
    } catch (error) {
      debugPrint('Audio setup failed: $error');
    }
  }

  static Future<void> setSound(bool value) async {
    sound = value;
    (await SharedPreferences.getInstance()).setBool(_soundKey, value);
  }

  static Future<void> setHaptics(bool value) async {
    haptics = value;
    (await SharedPreferences.getInstance()).setBool(_hapticsKey, value);
  }

  static void select() {
    if (haptics) unawaited(HapticFeedback.selectionClick());
  }

  static void click() {
    if (haptics) unawaited(HapticFeedback.lightImpact());
    unawaited(_play('tictactoe_click.mp3'));
  }

  static void move() {
    if (haptics) unawaited(HapticFeedback.selectionClick());
    unawaited(_play('move.mp3'));
  }

  static void good() {
    if (haptics) unawaited(HapticFeedback.mediumImpact());
    unawaited(_play('merge.mp3'));
  }

  static void bad() {
    if (haptics) unawaited(HapticFeedback.heavyImpact());
    unawaited(_play('tictactoe_click.mp3', rate: 0.7));
  }

  /// One of four tones, used by Simon Says.
  static void tone(int index) {
    if (haptics) unawaited(HapticFeedback.lightImpact());
    unawaited(_play('move.mp3', slot: 'tone$index', rate: 0.8 + index * 0.25));
  }

  static Future<void> _play(String file, {String? slot, double rate = 1}) async {
    if (!sound) return;
    try {
      final player = _players.putIfAbsent(slot ?? '$file@$rate', AudioPlayer.new);
      await player.play(AssetSource('audio/$file'));
      if (rate != 1) await player.setPlaybackRate(rate);
    } catch (error) {
      debugPrint('Sound failed: $error');
    }
  }
}
