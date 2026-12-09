import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/services/settings_storage.dart';

class _InMemorySettingsStorage implements SettingsStorage {
  String? raw;

  @override
  Future<String?> readRaw() async => raw;

  @override
  Future<void> writeRaw(String encoded) async {
    raw = encoded;
  }
}

class _FakeAudioPlayerHandle implements NexusAudioPlayerHandle {
  String? loadedAsset;
  LoopMode? loopMode;
  double volume = 1.0;
  Duration position = Duration.zero;
  bool _playing = false;
  bool disposed = false;
  int playCalls = 0;
  int pauseCalls = 0;
  Object? nextPlayError;

  @override
  bool get playing => _playing;

  @override
  bool get hasAudioSource => loadedAsset != null;

  @override
  Future<void> setAsset(String assetPath) async {
    loadedAsset = assetPath;
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {
    loopMode = mode;
  }

  @override
  Future<void> setVolume(double v) async {
    volume = v;
  }

  @override
  Future<void> seek(Duration pos) async {
    position = pos;
  }

  @override
  Future<void> play() async {
    playCalls++;
    final error = nextPlayError;
    if (error != null) {
      nextPlayError = null;
      throw error;
    }
    _playing = true;
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    _playing = false;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    _playing = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NexusAudioService — Web Autoplay, Lifecycle y SFX', () {
    late List<_FakeAudioPlayerHandle> createdPlayers;
    late NexusSettingsService settingsService;
    late NexusAudioService audioService;

    setUp(() {
      createdPlayers = [];
      settingsService = NexusSettingsService.forTest(
        storage: _InMemorySettingsStorage(),
      );
      audioService = NexusAudioService.forTest(
        playerFactory: () {
          final p = _FakeAudioPlayerHandle();
          createdPlayers.add(p);
          return p;
        },
        settingsService: settingsService,
        isWeb: true,
      );
    });

    tearDown(() async {
      await audioService.dispose();
    });

    test(
      'maneja rechazo de autoplay en Web sin error no capturado y desbloquea BGM al primer gesto',
      () async {
        await settingsService.update(
          const NexusSettings(bgmEnabled: true, bgmVolume: 0.40),
        );

        final bgmFake = _FakeAudioPlayerHandle()
          ..nextPlayError = Exception('NotAllowedError: play() failed');
        final localAudio = NexusAudioService.forTest(
          playerFactory: () => bgmFake,
          settingsService: settingsService,
          isWeb: true,
        );
        addTearDown(localAudio.dispose);

        await localAudio.startInvestigationAmbience();
        await Future<void>.delayed(Duration.zero);

        expect(bgmFake.loadedAsset, equals('assets/game/audio/bgm_investigation.m4a'));
        expect(bgmFake.loopMode, equals(LoopMode.one));
        expect(bgmFake.playing, isFalse);
        expect(localAudio.isBgmPendingUnlock, isTrue);

        // Simular primer clic o toque del jugador en la página Web
        localAudio.notifyUserGesture();
        await Future<void>.delayed(Duration.zero);

        expect(localAudio.isBgmPendingUnlock, isFalse);
        expect(bgmFake.playCalls, equals(2));
        expect(bgmFake.playing, isTrue);
      },
    );

    test('stopInvestigationAmbience y desactivar bgmEnabled cancelan el desbloqueo pendiente y pausan', () async {
      final bgmFake = _FakeAudioPlayerHandle()
        ..nextPlayError = Exception('NotAllowedError');
      final localAudio = NexusAudioService.forTest(
        playerFactory: () => bgmFake,
        settingsService: settingsService,
        isWeb: true,
      );
      addTearDown(localAudio.dispose);

      await localAudio.startInvestigationAmbience();
      await Future<void>.delayed(Duration.zero);
      expect(localAudio.isBgmPendingUnlock, isTrue);

      await localAudio.stopInvestigationAmbience();
      expect(localAudio.isBgmPendingUnlock, isFalse);

      // Iniciar con éxito y luego silenciar desde settings
      await localAudio.startInvestigationAmbience();
      await Future<void>.delayed(Duration.zero);
      expect(bgmFake.playing, isTrue);

      await settingsService.update(
        settingsService.current.copyWith(bgmEnabled: false),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bgmFake.playing, isFalse);
      expect(localAudio.isBgmPendingUnlock, isFalse);
    });

    test('disparos rápidos de SFX con AbortError no lanzan excepción ni rompen el reproductor', () async {
      await audioService.playSfx(NexusSfx.select);
      await Future<void>.delayed(Duration.zero);
      expect(createdPlayers.length, equals(1));
      final sfxPlayer = createdPlayers.first;
      expect(sfxPlayer.loadedAsset, equals(NexusSfx.select.assetPath));
      expect(sfxPlayer.playing, isTrue);

      sfxPlayer.nextPlayError = Exception('AbortError: interrupted by pause');
      await audioService.playSfx(NexusSfx.select);
      await Future<void>.delayed(Duration.zero);
      expect(sfxPlayer.playing, isFalse);

      // Siguiente clic debe reproducir normalmente
      await audioService.playSfx(NexusSfx.select);
      await Future<void>.delayed(Duration.zero);
      expect(sfxPlayer.playCalls, equals(3));
      expect(sfxPlayer.playing, isTrue);
    });

    test('AppLifecycleState.hidden pausa la música y AppLifecycleState.resumed la reanuda', () async {
      await audioService.startInvestigationAmbience();
      await Future<void>.delayed(Duration.zero);
      expect(createdPlayers.length, equals(1));
      final bgm = createdPlayers.first;
      expect(bgm.playing, isTrue);

      audioService.didChangeAppLifecycleState(AppLifecycleState.hidden);
      await Future<void>.delayed(Duration.zero);
      expect(bgm.playing, isFalse);

      audioService.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(bgm.playing, isTrue);
    });

    test('ajustes de volumen y silenciado sincronizan BGM y bloquean SFX cuando sfxEnabled == false', () async {
      await audioService.startInvestigationAmbience();
      await Future<void>.delayed(Duration.zero);
      final bgm = createdPlayers.first;
      expect(bgm.volume, closeTo(0.35, 0.001));

      await settingsService.update(
        settingsService.current.copyWith(bgmVolume: 0.72, sfxEnabled: false),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bgm.volume, closeTo(0.72, 0.001));

      await audioService.playSfx(NexusSfx.confirm);
      // Solo debe existir el reproductor de BGM; no debe haber instanciado reproductor de SFX
      expect(createdPlayers.length, equals(1));
    });

    test(
      'AppLifecycleState.inactive transitorio no interrumpe el BGM mientras hidden sí pausa y resumed reanuda',
      () async {
        await audioService.startInvestigationAmbience();
        await Future<void>.delayed(Duration.zero);
        final bgm = createdPlayers.first;
        expect(bgm.playing, isTrue);

        audioService.didChangeAppLifecycleState(AppLifecycleState.inactive);
        await Future<void>.delayed(Duration.zero);
        expect(bgm.playing, isTrue);

        audioService.didChangeAppLifecycleState(AppLifecycleState.hidden);
        await Future<void>.delayed(Duration.zero);
        expect(bgm.playing, isFalse);

        audioService.didChangeAppLifecycleState(AppLifecycleState.resumed);
        await Future<void>.delayed(Duration.zero);
        expect(bgm.playing, isTrue);
      },
    );
  });
}
