import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/utils/runtime_env.dart';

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

/// Contrato mínimo sobre un reproductor de audio para aislar `just_audio` en tests.
@visibleForTesting
abstract class NexusAudioPlayerHandle {
  bool get playing;
  bool get hasAudioSource;

  Future<void> setAsset(String assetPath);
  Future<void> setLoopMode(LoopMode mode);
  Future<void> setVolume(double volume);
  Future<void> seek(Duration position);
  Future<void> play();
  Future<void> pause();
  Future<void> dispose();
}

class _JustAudioPlayerHandle implements NexusAudioPlayerHandle {
  _JustAudioPlayerHandle() : _player = AudioPlayer();

  final AudioPlayer _player;

  @override
  bool get playing => _player.playing;

  @override
  bool get hasAudioSource => _player.audioSource != null;

  @override
  Future<void> setAsset(String assetPath) => _player.setAsset(assetPath);

  @override
  Future<void> setLoopMode(LoopMode mode) => _player.setLoopMode(mode);

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> dispose() => _player.dispose();
}

/// Servicio centralizado de ambientación sonora y feedback háptico mediante Just Audio.
///
/// Opera 100% offline, maneja políticas de autoplay en navegadores reintentando
/// automáticamente tras el primer gesto del usuario, gestiona suspensión en pestañas
/// ocultas y se desactiva de forma transparente durante tests unitarios por defecto.
class NexusAudioService with WidgetsBindingObserver {
  NexusAudioService._(
    this._playerFactory,
    this._settingsService,
    this._isWeb,
    this._forceActiveInTests,
  ) {
    _settingsService.notifier.addListener(_syncWithSettings);
  }

  static final NexusAudioService instance = NexusAudioService._(
    _JustAudioPlayerHandle.new,
    NexusSettingsService.instance,
    kIsWeb,
    false,
  );

  @visibleForTesting
  factory NexusAudioService.forTest({
    required NexusAudioPlayerHandle Function() playerFactory,
    required NexusSettingsService settingsService,
    bool isWeb = false,
  }) {
    return NexusAudioService._(
      playerFactory,
      settingsService,
      isWeb,
      true,
    );
  }

  static const String _bgmAsset = 'assets/game/audio/bgm_investigation.m4a';

  final NexusAudioPlayerHandle Function() _playerFactory;
  final NexusSettingsService _settingsService;
  final bool _isWeb;
  final bool _forceActiveInTests;

  final Map<NexusSfx, NexusAudioPlayerHandle> _sfxPlayers = {};
  final Map<NexusSfx, Future<NexusAudioPlayerHandle?>> _loadingSfx = {};
  final Map<NexusSfx, int> _sfxOpTokens = {};
  NexusAudioPlayerHandle? _bgmPlayer;
  bool _bgmActive = false;
  bool _pausedByLifecycle = false;
  bool _bgmPendingUnlock = false;
  bool _observerRegistered = false;
  bool _pointerRouteRegistered = false;
  bool _disposed = false;
  int _bgmOpToken = 0;

  @visibleForTesting
  bool get isBgmPendingUnlock => _bgmPendingUnlock;

  bool get _skipAudio => !_forceActiveInTests && !_isWeb && isFlutterTestEnv;

  void _ensureLifecycleObserver() {
    if (_observerRegistered || _skipAudio) return;
    try {
      WidgetsBinding.instance.addObserver(this);
      _observerRegistered = true;
    } catch (_) {}
  }

  void _armAutoplayUnlock() {
    if (!_bgmActive) return;
    _bgmPendingUnlock = true;
    if (_pointerRouteRegistered || _skipAudio) return;
    try {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_onGlobalPointerEvent);
      _pointerRouteRegistered = true;
    } catch (_) {}
  }

  void _disarmAutoplayUnlock() {
    _bgmPendingUnlock = false;
    if (!_pointerRouteRegistered) return;
    try {
      GestureBinding.instance.pointerRouter
          .removeGlobalRoute(_onGlobalPointerEvent);
    } catch (_) {}
    _pointerRouteRegistered = false;
  }

  void _onGlobalPointerEvent(PointerEvent event) {
    if (event is PointerDownEvent) {
      notifyUserGesture();
    }
  }

  /// Reintenta iniciar la ambientación musical cuando el navegador la bloqueó por
  /// política de autoplay y el usuario acaba de realizar una interacción válida.
  @visibleForTesting
  void notifyUserGesture() {
    if (!_bgmPendingUnlock || _disposed) return;
    _disarmAutoplayUnlock();
    final settings = _settingsService.current;
    if (!_bgmActive || !settings.bgmEnabled || settings.bgmVolume <= 0.01) {
      return;
    }
    final player = _bgmPlayer;
    if (player != null && player.hasAudioSource && !player.playing) {
      unawaited(
        player.setVolume(settings.bgmVolume.clamp(0.0, 1.0)).catchError((_) {}),
      );
      // Disparar play() en el mismo turno del evento para preservar transient activation en Safari.
      _startPlaybackSafely(player, isBgm: true);
      return;
    }
    unawaited(startInvestigationAmbience());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_skipAudio || _disposed) return;
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _disarmAutoplayUnlock();
      if (_bgmActive && (_bgmPlayer?.playing ?? false)) {
        _pausedByLifecycle = true;
        _bgmOpToken++;
        unawaited(_pauseBgmSafe());
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_pausedByLifecycle) {
        _pausedByLifecycle = false;
        final settings = _settingsService.current;
        if (_bgmActive && settings.bgmEnabled && settings.bgmVolume > 0.01) {
          unawaited(startInvestigationAmbience());
        }
      }
    }
  }

  Future<void> _pauseBgmSafe() async {
    try {
      await _bgmPlayer?.pause();
    } catch (_) {}
  }

  void _startPlaybackSafely(
    NexusAudioPlayerHandle player, {
    required bool isBgm,
  }) {
    try {
      final playFuture = player.play();
      unawaited(
        playFuture.catchError((Object e, StackTrace st) {
          if (kDebugMode) {
            debugPrint('[NexusAudioService] play() rechazado: $e');
          }
          if (isBgm &&
              _isWeb &&
              _bgmActive &&
              _settingsService.current.bgmEnabled &&
              _settingsService.current.bgmVolume > 0.01) {
            _armAutoplayUnlock();
          }
        }),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[NexusAudioService] Error síncrono en play(): $e');
      }
      if (isBgm &&
          _isWeb &&
          _bgmActive &&
          _settingsService.current.bgmEnabled &&
          _settingsService.current.bgmVolume > 0.01) {
        _armAutoplayUnlock();
      }
    }
  }

  Future<NexusAudioPlayerHandle?> _acquireSfxPlayer(NexusSfx sfx) {
    if (_disposed) return Future.value(null);
    final existing = _sfxPlayers[sfx];
    if (existing != null) return Future.value(existing);
    final inflight = _loadingSfx[sfx];
    if (inflight != null) return inflight;

    final future = () async {
      NexusAudioPlayerHandle? player;
      try {
        player = _playerFactory();
        await player.setAsset(sfx.assetPath);
        if (_disposed) {
          await player.dispose();
          return null;
        }
        _sfxPlayers[sfx] = player;
        return player;
      } catch (_) {
        await player?.dispose();
        return null;
      } finally {
        _loadingSfx.remove(sfx);
      }
    }();

    _loadingSfx[sfx] = future;
    return future;
  }

  Future<void> playSfx(NexusSfx sfx, {bool haptic = true}) async {
    if (_disposed) return;
    final settings = _settingsService.current;

    if (!_isWeb && haptic && settings.hapticsEnabled && !_skipAudio) {
      _triggerHaptic(sfx);
    }

    if (_isWeb && _bgmPendingUnlock) {
      notifyUserGesture();
    }

    if (!settings.sfxEnabled || settings.sfxVolume <= 0.01 || _skipAudio) {
      return;
    }

    _ensureLifecycleObserver();
    final opToken = (_sfxOpTokens[sfx] ?? 0) + 1;
    _sfxOpTokens[sfx] = opToken;

    try {
      final player = await _acquireSfxPlayer(sfx);
      if (player == null || _disposed || _sfxOpTokens[sfx] != opToken) return;
      if (player.playing) {
        await player.pause();
        if (_disposed || _sfxOpTokens[sfx] != opToken) return;
      }
      await player.seek(Duration.zero);
      if (_disposed || _sfxOpTokens[sfx] != opToken) return;
      await player.setVolume(settings.sfxVolume.clamp(0.0, 1.0));
      if (_disposed || _sfxOpTokens[sfx] != opToken) return;
      _startPlaybackSafely(player, isBgm: false);
    } catch (_) {
      // Fallback silencioso si el dispositivo no dispone de salida de audio o aborta reproducción rápida
    }
  }

  Future<void> startInvestigationAmbience() async {
    _bgmActive = true;
    _pausedByLifecycle = false;
    final token = ++_bgmOpToken;
    if (_skipAudio) return;
    _ensureLifecycleObserver();

    final settings = _settingsService.current;
    if (!settings.bgmEnabled || settings.bgmVolume <= 0.01) {
      _disarmAutoplayUnlock();
      return;
    }

    try {
      _bgmPlayer ??= _playerFactory();
      if (!_bgmPlayer!.hasAudioSource) {
        await _bgmPlayer!.setAsset(_bgmAsset);
        if (!_bgmActive || token != _bgmOpToken) return;
        await _bgmPlayer!.setLoopMode(LoopMode.one);
        if (!_bgmActive || token != _bgmOpToken) return;
      }
      await _bgmPlayer!.setVolume(settings.bgmVolume.clamp(0.0, 1.0));
      if (!_bgmActive ||
          token != _bgmOpToken ||
          !_settingsService.current.bgmEnabled) {
        return;
      }
      if (!_bgmPlayer!.playing) {
        _startPlaybackSafely(_bgmPlayer!, isBgm: true);
      }
    } catch (_) {
      if (_isWeb && _bgmActive && _settingsService.current.bgmEnabled) {
        _armAutoplayUnlock();
      }
    }
  }

  Future<void> stopInvestigationAmbience() async {
    _bgmActive = false;
    _pausedByLifecycle = false;
    _disarmAutoplayUnlock();
    _bgmOpToken++;
    if (_skipAudio) return;
    await _pauseBgmSafe();
  }

  void _syncWithSettings() {
    if (_skipAudio) return;
    final settings = _settingsService.current;
    try {
      if (settings.bgmEnabled && settings.bgmVolume > 0.01) {
        if (_bgmPlayer != null) {
          unawaited(
            _bgmPlayer!
                .setVolume(settings.bgmVolume.clamp(0.0, 1.0))
                .catchError((_) {}),
          );
          if (_bgmActive && !_bgmPlayer!.playing) {
            unawaited(startInvestigationAmbience());
          }
        } else if (_bgmActive) {
          unawaited(startInvestigationAmbience());
        }
      } else {
        _disarmAutoplayUnlock();
        if (_bgmPlayer != null && _bgmPlayer!.playing) {
          _bgmOpToken++;
          unawaited(_pauseBgmSafe());
        }
      }
    } catch (_) {}
  }

  /// Libera reproductores y observadores registrados.
  Future<void> dispose() async {
    _disposed = true;
    _bgmActive = false;
    _pausedByLifecycle = false;
    _disarmAutoplayUnlock();
    _bgmOpToken++;
    _sfxOpTokens.clear();
    _settingsService.notifier.removeListener(_syncWithSettings);
    if (_observerRegistered) {
      try {
        WidgetsBinding.instance.removeObserver(this);
      } catch (_) {}
      _observerRegistered = false;
    }
    try {
      await _bgmPlayer?.dispose();
    } catch (_) {}
    _bgmPlayer = null;
    for (final p in _sfxPlayers.values) {
      try {
        await p.dispose();
      } catch (_) {}
    }
    _sfxPlayers.clear();
    _loadingSfx.clear();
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
