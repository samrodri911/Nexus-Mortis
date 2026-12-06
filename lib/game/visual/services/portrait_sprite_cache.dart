import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';

/// Caché ligera de retratos de personajes como [ui.Image] para renderizado directo en Flame.
///
/// Si un asset no está disponible (por ejemplo, en tests unitarios aislados),
/// falla de forma silenciosa permitiendo el fallback tipográfico inmediato.
class PortraitSpriteCache {
  PortraitSpriteCache._();

  static final PortraitSpriteCache instance = PortraitSpriteCache._();

  final Map<String, ui.Image> _imagesByAsset = {};
  Future<void>? _preloadFuture;

  /// Número de retratos cargados actualmente en memoria (O(1)).
  int get loadedCount => _imagesByAsset.length;

  static const List<String> _allPortraitAssets = [
    'assets/game/portraits/suspect_juan.png',
    'assets/game/portraits/suspect_ana.png',
    'assets/game/portraits/suspect_carlos.png',
    'assets/game/portraits/suspect_maria.png',
    'assets/game/portraits/suspect_pedro.png',
    'assets/game/portraits/suspect_sofia.png',
    'assets/game/portraits/suspect_lucia.png',
    'assets/game/portraits/suspect_diego.png',
    'assets/game/portraits/victim.png',
  ];

  Future<void> preloadAll() {
    if (_imagesByAsset.length == _allPortraitAssets.length) {
      return Future.value();
    }
    return _preloadFuture ??= _preloadInternal();
  }

  Future<void> _preloadInternal() async {
    try {
      for (final path in _allPortraitAssets) {
        if (_imagesByAsset.containsKey(path)) continue;
        ui.Codec? codec;
        try {
          final data = await rootBundle.load(path);
          codec = await ui.instantiateImageCodec(
            data.buffer.asUint8List(),
            targetWidth: 128,
            targetHeight: 128,
          );
          final frame = await codec.getNextFrame();
          _imagesByAsset[path] = frame.image;
        } catch (_) {
          // Fallback silencioso en tests sin assets
        } finally {
          codec?.dispose();
        }
      }
    } finally {
      _preloadFuture = null;
    }
  }

  ui.Image? getForSuspect(
    String suspectId,
    String suspectName, {
    String? victimId,
  }) {
    final profile = SuspectVisualProfile.resolve(
      suspectId,
      suspectName,
      victimId: victimId,
    );
    return _imagesByAsset[profile.portraitAsset];
  }
}
