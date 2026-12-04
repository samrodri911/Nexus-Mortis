import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';

/// Tipos de efectos de sonido artesanales de investigación.
enum NexusSfx {
  select('assets/game/audio/sfx_select.wav'),
  candidate('assets/game/audio/sfx_candidate.wav'),
  eliminate('assets/game/audio/sfx_eliminate.wav'),
  confirm('assets/game/audio/sfx_confirm.wav'),
  paper('assets/game/audio/sfx_paper.wav'),
  error('assets/game/audio/sfx_error.wav'),
  solved('assets/game/audio/sfx_solved.wav');

  const NexusSfx(this.assetPath);
  final String assetPath;
}

/// Servicio centralizado de ambientación sonora y feedback háptico mediante Just Audio.
///
/// Opera 100% offline y se desactiva de forma transparente durante tests unitarios.
class NexusAudioService {
  NexusAudioService._() {
    NexusSettingsService.instance.notifier.addListener(_syncWithSettings);
  }

  static final NexusAudioService instance = NexusAudioService._();

  static const String _bgmAsset = 'assets/game/audio/bgm_investigation.wav';

  final Map<NexusSfx, AudioPlayer> _sfxPlayers = {};
  AudioPlayer? _bgmPlayer;
  bool _bgmActive = false;

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  Future<void> playSfx(NexusSfx sfx, {bool haptic = true}) async {
    final settings = NexusSettingsService.instance.current;

    if (haptic && settings.hapticsEnabled && !_isTestEnv) {
      _triggerHaptic(sfx);
    }

    if (!settings.sfxEnabled || settings.sfxVolume <= 0.01 || _isTestEnv) {
      return;
    }

    try {
      var player = _sfxPlayers[sfx];
      if (player == null) {
        player = AudioPlayer();
        await player.setAsset(sfx.assetPath);
        _sfxPlayers[sfx] = player;
      } else {
        await player.pause();
        await player.seek(Duration.zero);
      }
      await player.setVolume(settings.sfxVolume.clamp(0.0, 1.0));
      // No bloqueamos el hilo de UI esperando el final del audio
      // ignore: unawaited_futures
      player.play();
    } catch (_) {
      // Fallback silencioso si el dispositivo no dispone de salida de audio
    }
  }

  Future<void> startInvestigationAmbience() async {
    _bgmActive = true;
    if (_isTestEnv) return;
    final settings = NexusSettingsService.instance.current;
    if (!settings.bgmEnabled || settings.bgmVolume <= 0.01) return;

    try {
      _bgmPlayer ??= AudioPlayer();
      if (_bgmPlayer!.audioSource == null) {
        await _bgmPlayer!.setAsset(_bgmAsset);
        await _bgmPlayer!.setLoopMode(LoopMode.one);
      }
      await _bgmPlayer!.setVolume(settings.bgmVolume.clamp(0.0, 1.0));
      if (!_bgmPlayer!.playing) {
        // ignore: unawaited_futures
        _bgmPlayer!.play();
      }
    } catch (_) {
      // Fallback silencioso
    }
  }

  Future<void> stopInvestigationAmbience() async {
    _bgmActive = false;
    if (_isTestEnv) return;
    try {
      await _bgmPlayer?.pause();
    } catch (_) {}
  }

  void _syncWithSettings() {
    if (_isTestEnv) return;
    final settings = NexusSettingsService.instance.current;
    try {
      if (_bgmPlayer != null) {
        _bgmPlayer!.setVolume(settings.bgmVolume.clamp(0.0, 1.0));
        if (!settings.bgmEnabled && _bgmPlayer!.playing) {
          _bgmPlayer!.pause();
        } else if (settings.bgmEnabled && _bgmActive && !_bgmPlayer!.playing) {
          startInvestigationAmbience();
        }
      }
    } catch (_) {}
  }

  void _triggerHaptic(NexusSfx sfx) {
    try {
      switch (sfx) {
        case NexusSfx.select:
        case NexusSfx.paper:
          HapticFeedback.selectionClick();
          break;
        case NexusSfx.candidate:
        case NexusSfx.eliminate:
          HapticFeedback.lightImpact();
          break;
        case NexusSfx.confirm:
        case NexusSfx.solved:
          HapticFeedback.mediumImpact();
          break;
        case NexusSfx.error:
          HapticFeedback.heavyImpact();
          break;
      }
    } catch (_) {}
  }
}
