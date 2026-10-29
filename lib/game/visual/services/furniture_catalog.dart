import 'package:nexus_mortis/game/visual/models/furniture_catalog_entry.dart';
import 'package:nexus_mortis/game/visual/models/furniture_type.dart';
import 'package:nexus_mortis/game/visual/models/sprite_region.dart';
import 'package:nexus_mortis/game/visual/models/texture_atlas.dart';

/// Catálogo visual canónico de mobiliario para Nexus Mortis.
///
/// Este catálogo es **estrictamente presentacional**:
/// - NO crea ni modifica objetos lógicos, [CaseData], [CellData] ni [GroundTruth].
/// - Actúa como única fuente de verdad para vincular [FurnitureType], sprites de atlas
///   verificados y nombres en español empleados por las pistas.
class FurnitureCatalog {
  FurnitureCatalog._() {
    _registerInitialEntries();
  }

  static final FurnitureCatalog instance = FurnitureCatalog._();

  /// Identificador canónico del atlas de muebles de cocina.
  static const String kitchenAtlasId = 'furniture_kitchen';

  /// Ruta al asset de la hoja de texturas de cocina.
  static const String kitchenAtlasPath =
      'assets/game/atlases/furniture/furniture_sheet.png';

  /// Definición explícita y documentada de las 7 regiones verificadas en [kitchenAtlasPath].
  ///
  /// Dimensiones totales de la imagen fuente: 1024 × 559 píxeles (RGBA).
  static const TextureAtlas kitchenAtlas = TextureAtlas(
    id: kitchenAtlasId,
    assetPath: kitchenAtlasPath,
    regions: {
      // 1. Silla de comedor con cojín (vista top-down 2.5D)
      'chair_01': SpriteRegion(
        name: 'chair_01',
        x: 769.0,
        y: 302.0,
        width: 53.0,
        height: 109.0,
      ),
      // 2. Mesa cuadrada de madera
      'table_01': SpriteRegion(
        name: 'table_01',
        x: 231.0,
        y: 316.0,
        width: 99.0,
        height: 81.0,
      ),
      // 3. Mesa redonda de comedor
      'table_round_01': SpriteRegion(
        name: 'table_round_01',
        x: 413.0,
        y: 305.0,
        width: 106.0,
        height: 102.0,
      ),
      // 4. Alacena / armario de cocina en roble
      'cabinet_01': SpriteRegion(
        name: 'cabinet_01',
        x: 247.0,
        y: 149.0,
        width: 67.0,
        height: 132.0,
      ),
      // 5. Nevera moderna de acero inoxidable
      'refrigerator_01': SpriteRegion(
        name: 'refrigerator_01',
        x: 912.0,
        y: 12.0,
        width: 71.0,
        height: 124.0,
      ),
      // 6. Cocina eléctrica con horno
      'stove_01': SpriteRegion(
        name: 'stove_01',
        x: 55.0,
        y: 437.0,
        width: 74.0,
        height: 108.0,
      ),
      // 7. Fregadero con grifo cromado
      'sink_01': SpriteRegion(
        name: 'sink_01',
        x: 592.0,
        y: 434.0,
        width: 92.0,
        height: 111.0,
      ),
    },
  );

  final Map<String, FurnitureCatalogEntry> _entries = {};
  final Map<FurnitureType, FurnitureCatalogEntry> _entriesByType = {};

  void _registerInitialEntries() {
    // 1. Muebles de cocina / comedor (furniture_kitchen)
    register(const FurnitureCatalogEntry(
      id: 'chair_01',
      atlasId: kitchenAtlasId,
      regionName: 'chair_01',
      type: FurnitureType.chair,
      category: 'chair',
      defaultScaleRatio: 0.70,
    ));
    register(const FurnitureCatalogEntry(
      id: 'table_01',
      atlasId: kitchenAtlasId,
      regionName: 'table_01',
      type: FurnitureType.table,
      category: 'table',
      defaultScaleRatio: 0.75,
    ));
    register(const FurnitureCatalogEntry(
      id: 'table_round_01',
      atlasId: kitchenAtlasId,
      regionName: 'table_round_01',
      type: FurnitureType.roundTable,
      category: 'table',
      defaultScaleRatio: 0.75,
    ));
    register(const FurnitureCatalogEntry(
      id: 'cabinet_01',
      atlasId: kitchenAtlasId,
      regionName: 'cabinet_01',
      type: FurnitureType.cabinet,
      category: 'cabinet',
      defaultScaleRatio: 0.75,
    ));
    register(const FurnitureCatalogEntry(
      id: 'refrigerator_01',
      atlasId: kitchenAtlasId,
      regionName: 'refrigerator_01',
      type: FurnitureType.refrigerator,
      category: 'appliance',
      defaultScaleRatio: 0.75,
    ));
    register(const FurnitureCatalogEntry(
      id: 'stove_01',
      atlasId: kitchenAtlasId,
      regionName: 'stove_01',
      type: FurnitureType.stove,
      category: 'appliance',
      defaultScaleRatio: 0.75,
    ));
    register(const FurnitureCatalogEntry(
      id: 'sink_01',
      atlasId: kitchenAtlasId,
      regionName: 'sink_01',
      type: FurnitureType.sink,
      category: 'plumbing',
      defaultScaleRatio: 0.75,
    ));

    // 2. Muebles de dormitorio (furniture_bedroom)
    // bedroom_01 (21, 15, 135×127): Cama matrimonial de madera con dos almohadas.
    register(const FurnitureCatalogEntry(
      id: 'bed_01',
      atlasId: 'furniture_bedroom',
      regionName: 'bedroom_01',
      type: FurnitureType.bed,
      category: 'bed',
      defaultScaleRatio: 0.78,
    ));
    // bedroom_08 (215, 168, 123×118): Armario ropero de madera de 3 puertas.
    register(const FurnitureCatalogEntry(
      id: 'wardrobe_01',
      atlasId: 'furniture_bedroom',
      regionName: 'bedroom_08',
      type: FurnitureType.wardrobe,
      category: 'wardrobe',
      defaultScaleRatio: 0.75,
    ));
    // bedroom_22 (561, 457, 136×87): Caja / baúl de madera con herraje frontal.
    register(const FurnitureCatalogEntry(
      id: 'box_01',
      atlasId: 'furniture_bedroom',
      regionName: 'bedroom_22',
      type: FurnitureType.box,
      category: 'box',
      defaultScaleRatio: 0.72,
    ));

    // 3. Muebles de biblioteca / estudio (furniture_library)
    // library_01 (16, 10, 138×132): Librero de madera de dos cuerpos con repisas.
    register(const FurnitureCatalogEntry(
      id: 'bookshelf_01',
      atlasId: 'furniture_library',
      regionName: 'library_01',
      type: FurnitureType.bookcase,
      category: 'bookshelf',
      defaultScaleRatio: 0.76,
    ));
    // library_08 (211, 178, 121×88): Escritorio clásico con dos cajoneras laterales y hueco central.
    register(const FurnitureCatalogEntry(
      id: 'desk_01',
      atlasId: 'furniture_library',
      regionName: 'library_08',
      type: FurnitureType.desk,
      category: 'desk',
      defaultScaleRatio: 0.76,
    ));

    // 4. Objetos de jardín y museo con sprite verificado
    // garden_11 (299, 173, 102×97): Maceta / macetón circular de piedra con plantas.
    register(const FurnitureCatalogEntry(
      id: 'plant_01',
      atlasId: 'decorations_garden',
      regionName: 'garden_11',
      type: FurnitureType.plant,
      category: 'plant',
      defaultScaleRatio: 0.72,
    ));
    // garden_09 (23, 170, 114×113): Fuente ornamental circular de piedra con agua.
    register(const FurnitureCatalogEntry(
      id: 'fountain_01',
      atlasId: 'decorations_garden',
      regionName: 'garden_09',
      type: FurnitureType.fountain,
      category: 'fountain',
      defaultScaleRatio: 0.76,
    ));
    // garden_16 (942, 149, 51×125): Estatua clásica de mármol sobre pedestal.
    register(const FurnitureCatalogEntry(
      id: 'statue_01',
      atlasId: 'decorations_garden',
      regionName: 'garden_16',
      type: FurnitureType.statue,
      category: 'statue',
      defaultScaleRatio: 0.76,
    ));
    // museum_01 (17, 13, 94×114): Cuadro clásico con marco dorado.
    register(const FurnitureCatalogEntry(
      id: 'painting_01',
      atlasId: 'decorations_museum',
      regionName: 'museum_01',
      type: FurnitureType.painting,
      category: 'painting',
      defaultScaleRatio: 0.74,
    ));
  }

  /// Registra una nueva entrada en el catálogo.
  void register(FurnitureCatalogEntry entry) {
    _entries[entry.id] = entry;
    if (entry.type != null) {
      _entriesByType[entry.type!] = entry;
    }
  }

  /// Obtiene una entrada del catálogo por su ID.
  FurnitureCatalogEntry? getEntry(String id) => _entries[id];

  /// Obtiene la entrada visual asociada a un [FurnitureType] canónico,
  /// o `null` si dicho tipo utiliza fallback vectorial explícito (ej. [FurnitureType.lamp], [FurnitureType.clock]).
  FurnitureCatalogEntry? getEntryForType(FurnitureType type) {
    if (type.usesVectorFallback) return null;
    return _entriesByType[type] ??
        (type.catalogEntryId != null ? _entries[type.catalogEntryId!] : null);
  }

  /// Verifica si existe una entrada con el ID especificado.
  bool hasEntry(String id) => _entries.containsKey(id);

  /// Lista de todas las entradas registradas.
  List<FurnitureCatalogEntry> get allEntries => _entries.values.toList();

  /// Resuelve el [FurnitureType] canónico correspondiente a un identificador lógico o etiqueta.
  FurnitureType? resolveType(String objectId, {String? label}) {
    return FurnitureType.tryParse(objectId, label: label);
  }

  /// Resuelve el nombre visible canónico en español para un objeto lógico.
  String? resolveSpanishName(String objectId, {String? label}) {
    final type = resolveType(objectId, label: label);
    return type?.spanishName;
  }

  /// Resuelve la entrada de sprite en el catálogo a partir de la identidad de un objeto lógico.
  ///
  /// - Si el objeto corresponde a un [FurnitureType] con sprite verificado, retorna su entrada.
  /// - Si el objeto corresponde a un [FurnitureType] sin sprite en los atlas actuales
  ///   ([FurnitureType.lamp] o [FurnitureType.clock]), retorna `null` para activar el
  ///   fallback vectorial exacto en [ArchitecturalFurnitureRenderer].
  /// - Nunca asigna un sprite de otro tipo de mueble.
  FurnitureCatalogEntry? findEntryForLogicalObject(String objectId, {String? label}) {
    final type = FurnitureType.tryParse(objectId, label: label);
    if (type != null) {
      return getEntryForType(type);
    }

    // Si se consulta directamente por el ID de un sprite registrado en el catálogo
    if (hasEntry(objectId)) {
      return getEntry(objectId);
    }

    return null;
  }
}
