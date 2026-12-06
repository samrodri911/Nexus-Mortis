import 'dart:math';

import 'package:nexus_mortis/game/board/models/zone_visual_theme.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_theme.dart';
import 'package:nexus_mortis/game/visual/models/furniture_type.dart';
import 'package:nexus_mortis/game/visual/models/room_archetype.dart';
import 'package:nexus_mortis/game/visual/models/visual_map_plan.dart';
import 'package:nexus_mortis/game/visual/services/room_archetype_resolver.dart';
import 'package:nexus_mortis/game/visual/services/theme_item_compatibility.dart';

/// Construye el plan visual procedural completo para un caso/mapa.
///
/// El plan se genera UNA SOLA VEZ por caso y se mantiene estable durante
/// toda la sesión de juego. Los `resize()` solo recalculan posiciones y escalas;
/// nunca regeneran decisiones visuales.
///
/// Reglas de integridad:
/// - SOLO lee datos del caso (zonas, celdas bloqueadas, tema).
/// - NUNCA modifica `CaseData`, `CellData`, `PlacedObjectData`, `GroundTruth`,
///   solver, replay, pistas, candidatos, X, Auto-X ni persistencia.
/// - El RNG visual es completamente independiente del RNG del puzzle.
class VisualMapBuilder {
  const VisualMapBuilder._();

  /// Genera un [VisualMapPlan] determinista para el caso dado.
  ///
  /// El [caseSeed] debe derivarse de datos estables del caso (ej. caseId hash).
  /// El resultado es determinista: mismo seed → mismas decisiones visuales
  /// en cualquier plataforma.
  static VisualMapPlan build({
    required List<ZoneData> zones,
    required Set<CellPosition> blockedCells,
    required int caseSeed,
    ZoneTheme? theme,
    Set<String> logicalObjectIds = const {},
    Map<String, CellPosition> zoneNameCells = const {},
    bool suppressEmptyRoomDecorations = false,
  }) {
    final rooms = <String, RoomVisualPlan>{};
    TileType? previousFloor;

    for (int i = 0; i < zones.length; i++) {
      final zone = zones[i];
      final archetype = RoomArchetypeResolver.resolve(
        zone.name ?? '',
        theme,
      );

      // Seed determinista por zona: combina seed del caso con índice y ID
      final zoneSeed = _deterministicHash(caseSeed, zone.id, i);
      final rng = Random(zoneSeed);

      // Seleccionar suelo con prioridad estricta de identidad
      final floorTileType = _pickFloor(
        archetype: archetype,
        zoneName: zone.name ?? '',
        rng: rng,
        previousFloor: previousFloor,
      );
      previousFloor = floorTileType;

      // Determinar si lleva alfombra
      final hasRug = _evaluateRug(
        archetype: archetype,
        zoneName: zone.name ?? '',
        theme: theme,
      );

      // Evaluar decoraciones visuales sin ambigüedad con objetos lógicos
      final decorations = _evaluateDecorations(
        zone: zone,
        archetype: archetype,
        blockedCells: blockedCells,
        theme: theme,
        logicalObjectIds: logicalObjectIds,
        zoneNameCell: zoneNameCells[zone.id],
        suppressEmptyRoomDecorations: suppressEmptyRoomDecorations,
        rng: rng,
      );

      rooms[zone.id] = RoomVisualPlan(
        zoneId: zone.id,
        archetype: archetype,
        floorTileType: floorTileType,
        hasRug: hasRug,
        decorations: decorations,
      );
    }

    return VisualMapPlan(rooms: rooms, seed: caseSeed);
  }

  /// Selecciona el TileType adecuado priorizando la identidad de la habitación,
  /// luego el arquetipo y temática general.
  static TileType _pickFloor({
    required RoomArchetype archetype,
    required String zoneName,
    required Random rng,
    TileType? previousFloor,
  }) {
    final norm = ThemeItemCompatibility.normalize(zoneName);

    // 1. Identidad específica de la habitación (máxima prioridad)
    if (norm.contains('estanque') || norm.contains('loto')) {
      return TileType.water;
    }
    if (norm.contains('rosaleda')) {
      return TileType.gardenSoil;
    }
    if (norm.contains('huerto')) {
      return TileType.gardenSoil;
    }
    if (norm.contains('cocina')) {
      return TileType.checkerboard;
    }
    if (norm.contains('biblio') || norm.contains('despacho') || norm.contains('archivo')) {
      return TileType.woodPlanks;
    }

    // 2. Función y candidatos del arquetipo
    final candidates = archetype.floorCandidates;
    if (candidates.isEmpty) return TileType.classicTiles;
    if (candidates.length == 1) return candidates[0];

    // Preferencia para habitaciones genéricas: evitar repetir suelo si hay alternativas
    if (previousFloor != null && candidates.contains(previousFloor) && candidates.length > 1) {
      final filtered = candidates.where((c) => c != previousFloor).toList();
      return filtered[rng.nextInt(filtered.length)];
    }

    return candidates[rng.nextInt(candidates.length)];
  }

  /// Evalúa si la habitación debería tener alfombra según su RugPolicy.
  static bool _evaluateRug({
    required RoomArchetype archetype,
    required String zoneName,
    ZoneTheme? theme,
  }) {
    switch (archetype.rugPolicy) {
      case RugPolicy.always:
        return true;
      case RugPolicy.never:
        return false;
      case RugPolicy.ifNoble:
        if (theme != null) {
          return theme.nobleZoneNames.contains(zoneName);
        }
        return false;
    }
  }

  /// Evalúa y genera decoraciones visuales para una zona.
  ///
  /// Reglas estrictas:
  /// - Habitaciones de 1 a 3 celdas: máximo 1 elemento decorativo adicional.
  /// - Habitaciones de 4 o más celdas: máximo 2 elementos decorativos adicionales.
  /// - Excluye la celda del nombre de la habitación para evitar solapamientos.
  /// - Excluye cualquier elemento decorativo que comparta identidad con los objetos lógicos del caso.
  /// - Nunca coloca dos decoraciones idénticas en la misma habitación.
  static List<VisualPlacement> _evaluateDecorations({
    required ZoneData zone,
    required RoomArchetype archetype,
    required Set<CellPosition> blockedCells,
    required ZoneTheme? theme,
    required Set<String> logicalObjectIds,
    required CellPosition? zoneNameCell,
    bool suppressEmptyRoomDecorations = false,
    required Random rng,
  }) {
    if (archetype.decorationDensity == DecorationDensity.none) return const [];

    final zoneCellCount = zone.cells.length;
    final logicalCount = zone.cells.where(blockedCells.contains).length;
    if (suppressEmptyRoomDecorations && logicalCount == 0) {
      return const [];
    }

    // Celdas libres no ocupadas por objetos lógicos
    final freeCells = zone.cells.where((c) => !blockedCells.contains(c)).toList();
    if (freeCells.isEmpty) return const [];

    // Celdas elegibles (excluyendo la celda del nombre de zona si la habitación tiene >1 celda)
    final eligibleCells = (zoneCellCount > 1 && zoneNameCell != null)
        ? freeCells.where((c) => c != zoneNameCell).toList()
        : freeCells;

    if (eligibleCells.isEmpty) return const [];

    // Límites de densidad:
    // 1-3 celdas: máx 1; 4+ celdas: máx 2
    int maxAllowed;
    if (zoneCellCount <= 3) {
      if (zoneCellCount <= 2 || logicalCount >= 1 || eligibleCells.isEmpty) {
        maxAllowed = (zoneCellCount == 3 && logicalCount == 0) ? 1 : 0;
      } else {
        maxAllowed = 1;
      }
    } else {
      if (logicalCount >= 2) {
        maxAllowed = 0;
      } else if (logicalCount == 1) {
        maxAllowed = 1;
      } else {
        maxAllowed = 2;
      }
    }

    if (archetype.decorationDensity == DecorationDensity.sparse && maxAllowed > 1) {
      maxAllowed = 1;
    }

    final targetCount = min(maxAllowed, eligibleCells.length);
    if (targetCount <= 0) return const [];

    // Obtener pool temático validado por ThemeItemCompatibility y libre de tipos lógicos canónicos
    final pool = ThemeItemCompatibility.getCompatibleDecorations(
      zoneName: zone.name ?? '',
      theme: theme,
      archetype: archetype,
    );
    final filteredPool = pool
        .where((id) => FurnitureType.fromLogicalId(id) == null)
        .where((id) => !ThemeItemCompatibility.isAmbiguousWithLogicalObjects(id, logicalObjectIds))
        .where((id) => !ThemeItemCompatibility.isItemForbidden(
              id,
              zoneName: zone.name ?? '',
              theme: theme,
              archetype: archetype,
            ))
        .toList();

    if (filteredPool.isEmpty) return const [];

    // Seleccionar de forma determinista celdas y decoraciones sin repetición
    eligibleCells.shuffle(rng);
    filteredPool.shuffle(rng);

    final selectedCells = eligibleCells.take(targetCount).toList();
    final result = <VisualPlacement>[];

    final distinctCount = min(selectedCells.length, filteredPool.length);
    for (int i = 0; i < distinctCount; i++) {
      result.add(VisualPlacement(
        row: selectedCells[i].row,
        col: selectedCells[i].col,
        objectId: filteredPool[i],
        zoneId: zone.id,
      ));
    }

    return result;
  }

  /// Hash determinista multiplataforma.
  ///
  /// NO usa `hashCode` de Dart (no estable entre plataformas/isolates).
  /// Combina el seed del caso con el ID de la zona y su índice.
  static int _deterministicHash(int caseSeed, String zoneId, int zoneIndex) {
    int hash = caseSeed & 0x7FFFFFFF;
    for (int i = 0; i < zoneId.length; i++) {
      hash = ((hash * 31) + zoneId.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    hash = ((hash * 37) + zoneIndex) & 0x7FFFFFFF;
    return hash;
  }
}
