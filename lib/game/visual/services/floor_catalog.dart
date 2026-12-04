import 'package:nexus_mortis/game/board/models/zone_visual_theme.dart';
import 'package:nexus_mortis/game/visual/models/floor_catalog_entry.dart';

/// Catálogo visual de suelos y texturas de habitación para Nexus Mortis.
///
/// Este catálogo es **estrictamente presentacional**:
/// - NO crea ni modifica zonas, tamaños de celda, bloqueos ni datos de gameplay.
/// - Conecta identificadores de suelos con texturas del atlas `floors_general`
///   y garantiza fallback inmediato e impecable a los patrones vectoriales de [TileType].
class FloorCatalog {
  FloorCatalog._() {
    _registerInitialEntries();
  }

  static final FloorCatalog instance = FloorCatalog._();

  final Map<String, FloorCatalogEntry> _entries = {};

  void _registerInitialEntries() {
    register(const FloorCatalogEntry(
      id: 'wood_parquet',
      displayName: 'Parquet de Madera',
      fallbackTileType: TileType.woodPlanks,
      atlasId: 'floors_general',
      regionName: 'wood_parquet',
    ));
    register(const FloorCatalogEntry(
      id: 'wood_planks',
      displayName: 'Tablones de Roble',
      fallbackTileType: TileType.woodPlanks,
      atlasId: 'floors_general',
      regionName: 'wood_planks',
    ));
    register(const FloorCatalogEntry(
      id: 'tile_kitchen',
      displayName: 'Baldosa de Cocina',
      fallbackTileType: TileType.checkerboard,
      atlasId: 'floors_general',
      regionName: 'tile_checkerboard',
    ));
    register(const FloorCatalogEntry(
      id: 'tile_checkerboard',
      displayName: 'Ajedrezado Clásico',
      fallbackTileType: TileType.checkerboard,
      atlasId: 'floors_general',
      regionName: 'tile_checkerboard',
    ));
    register(const FloorCatalogEntry(
      id: 'stone_ancient',
      displayName: 'Piedra / Losa Maciza',
      fallbackTileType: TileType.stone,
      atlasId: 'floors_general',
      regionName: 'stone_ancient',
    ));
    register(const FloorCatalogEntry(
      id: 'marble_hall',
      displayName: 'Mármol / Travertino Clásico',
      fallbackTileType: TileType.classicTiles,
      atlasId: 'floors_general',
      regionName: 'marble_hall',
    ));
    register(const FloorCatalogEntry(
      id: 'carpet_lounge',
      displayName: 'Moqueta de Salón',
      fallbackTileType: TileType.carpet,
      atlasId: 'floors_general',
      regionName: 'carpet_lounge',
    ));
    register(const FloorCatalogEntry(
      id: 'water_pond',
      displayName: 'Superficie de Agua / Estanque',
      fallbackTileType: TileType.water,
      atlasId: 'floors_general',
      regionName: 'water_pond',
    ));
    register(const FloorCatalogEntry(
      id: 'garden_soil',
      displayName: 'Tierra / Pavimento de Jardín',
      fallbackTileType: TileType.gardenSoil,
      atlasId: 'floors_general',
      regionName: 'garden_soil',
    ));
  }

  /// Registra o actualiza una entrada en el catálogo de suelos.
  void register(FloorCatalogEntry entry) {
    _entries[entry.id] = entry;
  }

  /// Obtiene una entrada del catálogo por su ID.
  FloorCatalogEntry? getEntry(String id) => _entries[id];

  /// Comprueba si existe una entrada con el ID especificado.
  bool hasEntry(String id) => _entries.containsKey(id);

  /// Lista de todas las entradas registradas en el catálogo.
  List<FloorCatalogEntry> get allEntries => _entries.values.toList();

  /// Resuelve el [TileType] correspondiente a un [floorId].
  ///
  /// Si el [floorId] no está registrado, retorna [TileType.classicTiles] como fallback seguro.
  TileType resolveTileType(String floorId) {
    return _entries[floorId]?.fallbackTileType ?? TileType.classicTiles;
  }

  /// Retorna una entrada de catálogo representativa para un [TileType].
  FloorCatalogEntry getFloorForTileType(TileType type) {
    switch (type) {
      case TileType.woodPlanks:
        return _entries['wood_parquet']!;
      case TileType.checkerboard:
        return _entries['tile_checkerboard']!;
      case TileType.stone:
        return _entries['stone_ancient']!;
      case TileType.classicTiles:
        return _entries['marble_hall']!;
      case TileType.carpet:
        return _entries['carpet_lounge']!;
      case TileType.water:
        return _entries['water_pond']!;
      case TileType.gardenSoil:
        return _entries['garden_soil']!;
    }
  }
}
