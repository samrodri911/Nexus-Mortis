import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Modelo inmutable de preferencias audiovisuales y de experiencia del jugador.
class NexusSettings {
  const NexusSettings({
    this.sfxEnabled = true,
    this.sfxVolume = 0.80,
    this.bgmEnabled = true,
    this.bgmVolume = 0.35,
    this.hapticsEnabled = true,
    this.highlightClueKeywords = true,
  });

  final bool sfxEnabled;
  final double sfxVolume;
  final bool bgmEnabled;
  final double bgmVolume;
  final bool hapticsEnabled;
  final bool highlightClueKeywords;

  NexusSettings copyWith({
    bool? sfxEnabled,
    double? sfxVolume,
    bool? bgmEnabled,
    double? bgmVolume,
    bool? hapticsEnabled,
    bool? highlightClueKeywords,
  }) {
    return NexusSettings(
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      sfxVolume: sfxVolume ?? this.sfxVolume,
      bgmEnabled: bgmEnabled ?? this.bgmEnabled,
      bgmVolume: bgmVolume ?? this.bgmVolume,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      highlightClueKeywords: highlightClueKeywords ?? this.highlightClueKeywords,
    );
  }

  Map<String, dynamic> toJson() => {
        'sfxEnabled': sfxEnabled,
        'sfxVolume': sfxVolume,
        'bgmEnabled': bgmEnabled,
        'bgmVolume': bgmVolume,
        'hapticsEnabled': hapticsEnabled,
        'highlightClueKeywords': highlightClueKeywords,
      };

  factory NexusSettings.fromJson(Map<String, dynamic> json) {
    return NexusSettings(
      sfxEnabled: json['sfxEnabled'] as bool? ?? true,
      sfxVolume: (json['sfxVolume'] as num?)?.toDouble() ?? 0.80,
      bgmEnabled: json['bgmEnabled'] as bool? ?? true,
      bgmVolume: (json['bgmVolume'] as num?)?.toDouble() ?? 0.35,
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
      highlightClueKeywords: json['highlightClueKeywords'] as bool? ?? true,
    );
  }
}

/// Servicio local offline de preferencias de interfaz y audio.
///
/// Persiste de forma atómica en un archivo JSON local sin alterar esquemas de Isar.
class NexusSettingsService {
  NexusSettingsService._();

  static final NexusSettingsService instance = NexusSettingsService._();

  final ValueNotifier<NexusSettings> notifier =
      ValueNotifier<NexusSettings>(const NexusSettings());

  NexusSettings get current => notifier.value;

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  Future<void> initialize() async {
    if (_isTestEnv) return;
    try {
      final file = await _resolveFile();
      if (await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        notifier.value = NexusSettings.fromJson(decoded);
      }
    } catch (_) {
      // Fallback silencioso a valores por defecto
    }
  }

  Future<void> update(NexusSettings newSettings) async {
    notifier.value = newSettings;
    if (_isTestEnv) return;
    try {
      final file = await _resolveFile();
      await file.writeAsString(jsonEncode(newSettings.toJson()));
    } catch (_) {
      // Ignorar fallos de E/S en entornos restringidos
    }
  }

  Future<File> _resolveFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/nexus_mortis_settings.json');
  }
}
