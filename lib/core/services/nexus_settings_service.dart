import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:nexus_mortis/core/services/settings_storage.dart';
import 'package:nexus_mortis/core/utils/runtime_env.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';

/// Modelo inmutable de preferencias audiovisuales y de experiencia del jugador.
class NexusSettings {
  const NexusSettings({
    this.sfxEnabled = true,
    this.sfxVolume = 0.80,
    this.bgmEnabled = true,
    this.bgmVolume = 0.35,
    this.hapticsEnabled = true,
    this.highlightClueKeywords = true,
    this.reducedMotion = false,
    this.hasCompletedOnboarding = false,
    this.replayOnboardingRequested = false,
  });

  final bool sfxEnabled;
  final double sfxVolume;
  final bool bgmEnabled;
  final double bgmVolume;
  final bool hapticsEnabled;
  final bool highlightClueKeywords;
  final bool reducedMotion;
  final bool hasCompletedOnboarding;
  final bool replayOnboardingRequested;

  NexusSettings copyWith({
    bool? sfxEnabled,
    double? sfxVolume,
    bool? bgmEnabled,
    double? bgmVolume,
    bool? hapticsEnabled,
    bool? highlightClueKeywords,
    bool? reducedMotion,
    bool? hasCompletedOnboarding,
    bool? replayOnboardingRequested,
  }) {
    return NexusSettings(
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      sfxVolume: sfxVolume ?? this.sfxVolume,
      bgmEnabled: bgmEnabled ?? this.bgmEnabled,
      bgmVolume: bgmVolume ?? this.bgmVolume,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      highlightClueKeywords: highlightClueKeywords ?? this.highlightClueKeywords,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      replayOnboardingRequested:
          replayOnboardingRequested ?? this.replayOnboardingRequested,
    );
  }

  Map<String, dynamic> toJson() => {
        'sfxEnabled': sfxEnabled,
        'sfxVolume': sfxVolume,
        'bgmEnabled': bgmEnabled,
        'bgmVolume': bgmVolume,
        'hapticsEnabled': hapticsEnabled,
        'highlightClueKeywords': highlightClueKeywords,
        'reducedMotion': reducedMotion,
        'hasCompletedOnboarding': hasCompletedOnboarding,
        'replayOnboardingRequested': replayOnboardingRequested,
      };

  factory NexusSettings.fromJson(Map<String, dynamic> json) {
    return NexusSettings(
      sfxEnabled: json['sfxEnabled'] as bool? ?? true,
      sfxVolume: (json['sfxVolume'] as num?)?.toDouble() ?? 0.80,
      bgmEnabled: json['bgmEnabled'] as bool? ?? true,
      bgmVolume: (json['bgmVolume'] as num?)?.toDouble() ?? 0.35,
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
      highlightClueKeywords: json['highlightClueKeywords'] as bool? ?? true,
      reducedMotion: json['reducedMotion'] as bool? ?? false,
      hasCompletedOnboarding: json['hasCompletedOnboarding'] as bool? ?? false,
      replayOnboardingRequested:
          json['replayOnboardingRequested'] as bool? ?? false,
    );
  }
}

/// Servicio local offline de preferencias de interfaz y audio.
///
/// Persiste en JSON atómico en plataformas nativas y en IndexedDB en Flutter Web,
/// sin depender de `dart:io` en código compartido y reportando errores mediante
/// [lastStorageError].
class NexusSettingsService {
  NexusSettingsService._([
    SettingsStorage? storage,
    this._hasCustomStorage = false,
  ]) : _storage = storage ?? createDefaultSettingsStorage();

  static final NexusSettingsService instance = NexusSettingsService._();

  @visibleForTesting
  factory NexusSettingsService.forTest({required SettingsStorage storage}) {
    return NexusSettingsService._(storage, true);
  }

  final SettingsStorage _storage;
  final bool _hasCustomStorage;

  final ValueNotifier<NexusSettings> notifier =
      ValueNotifier<NexusSettings>(const NexusSettings());

  /// Último error de lectura/escritura ocurrido al persistir preferencias.
  final ValueNotifier<String?> lastStorageError = ValueNotifier<String?>(null);

  NexusSettings get current => notifier.value;

  Future<void> _writeChain = Future.value();

  bool get _shouldSkipDisk => !_hasCustomStorage && !kIsWeb && isFlutterTestEnv;

  void clearStorageError() {
    lastStorageError.value = null;
  }

  Future<void> initialize() async {
    if (_shouldSkipDisk) return;
    await _writeChain;
    try {
      final raw = await _storage.readRaw();
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        notifier.value = NexusSettings.fromJson(decoded);
      }
      lastStorageError.value = null;
    } on StorageException catch (e, st) {
      debugPrint('[NexusSettingsService.initialize] $e\n$st');
      lastStorageError.value = e.message;
    } catch (e, st) {
      debugPrint('[NexusSettingsService.initialize] Error leyendo preferencias: $e\n$st');
      lastStorageError.value =
          'La configuración guardada estaba dañada; se restauraron los valores por defecto.';
    }
  }

  /// Actualiza el estado reactivo en memoria de inmediato (ideal para sliders en arrastre)
  /// sin saturar el almacenamiento en cada frame.
  void updateInMemory(NexusSettings newSettings) {
    notifier.value = newSettings;
  }

  /// Persiste de forma serializada el estado actual.
  Future<void> persistCurrent() => _enqueueWrite(notifier.value);

  Future<void> update(NexusSettings newSettings) {
    updateInMemory(newSettings);
    return _enqueueWrite(newSettings);
  }

  Future<void> _enqueueWrite(NexusSettings snapshot) {
    if (_shouldSkipDisk) return Future.value();
    final encoded = jsonEncode(snapshot.toJson());
    _writeChain = _writeChain.then((_) async {
      try {
        await _storage.writeRaw(encoded);
        lastStorageError.value = null;
      } on StorageException catch (e, st) {
        debugPrint('[NexusSettingsService._enqueueWrite] $e\n$st');
        lastStorageError.value = e.message;
      } catch (e, st) {
        debugPrint('[NexusSettingsService._enqueueWrite] $e\n$st');
        lastStorageError.value = 'No se pudo guardar la configuración local.';
      }
    });
    return _writeChain;
  }

  /// Espera a que finalice cualquier escritura pendiente (útil en cierre o tests).
  Future<void> flushWrites() => _writeChain;
}
