import 'package:nexus_mortis/game/visual/models/decoration_catalog_entry.dart';

/// Catálogo visual de decoración secundaria para Nexus Mortis.
///
/// Este catálogo es **estrictamente presentacional**:
/// - NO crea ni modifica objetos lógicos, [CaseData], [CellData] ni [GroundTruth].
/// - Actúa exclusivamente como registro y mapeo de sprites decorativos secundarios
///   para enriquecer las habitaciones sin bloquear celdas.
/// - Si un sprite no está registrado, el sistema activa automáticamente el fallback
///   a [ArchitecturalFurnitureRenderer].
class DecorationCatalog {
  DecorationCatalog._() {
    _registerInitialEntries();
  }

  static final DecorationCatalog instance = DecorationCatalog._();

  final Map<String, DecorationCatalogEntry> _entries = {};

  void _registerInitialEntries() {
    // 1. Jardín botánico (decorations_garden)
    register(const DecorationCatalogEntry(
      id: 'obj_fuente',
      atlasId: 'decorations_garden',
      regionName: 'garden_09',
      category: 'fountain',
      defaultScaleRatio: 0.78,
    ));
    register(const DecorationCatalogEntry(
      id: 'obj_banco',
      atlasId: 'decorations_garden',
      regionName: 'garden_13',
      category: 'bench',
      defaultScaleRatio: 0.72,
    ));
    register(const DecorationCatalogEntry(
      id: 'obj_maceta',
      atlasId: 'decorations_garden',
      regionName: 'garden_11',
      category: 'plant',
      defaultScaleRatio: 0.72,
    ));
    register(const DecorationCatalogEntry(
      id: 'obj_arbusto',
      atlasId: 'decorations_garden',
      regionName: 'garden_06',
      category: 'plant',
      defaultScaleRatio: 0.70,
    ));

    // 2. Museo / Archivo / Teatro (decorations_museum)
    register(const DecorationCatalogEntry(
      id: 'obj_estatua',
      atlasId: 'decorations_museum',
      regionName: 'museum_11',
      category: 'statue',
      defaultScaleRatio: 0.76,
    ));
    register(const DecorationCatalogEntry(
      id: 'obj_cuadro',
      atlasId: 'decorations_museum',
      regionName: 'museum_01',
      category: 'painting',
      defaultScaleRatio: 0.74,
    ));
    register(const DecorationCatalogEntry(
      id: 'obj_sarcofago',
      atlasId: 'decorations_museum',
      regionName: 'museum_29',
      category: 'relic',
      defaultScaleRatio: 0.78,
    ));
    register(const DecorationCatalogEntry(
      id: 'obj_pedestal',
      atlasId: 'decorations_museum',
      regionName: 'museum_04',
      category: 'pedestal',
      defaultScaleRatio: 0.72,
    ));
    register(const DecorationCatalogEntry(
      id: 'obj_vitrina',
      atlasId: 'decorations_museum',
      regionName: 'museum_05',
      category: 'showcase',
      defaultScaleRatio: 0.75,
    ));
    register(const DecorationCatalogEntry(
      id: 'obj_baul',
      atlasId: 'decorations_museum',
      regionName: 'museum_14',
      category: 'chest',
      defaultScaleRatio: 0.72,
    ));
    register(const DecorationCatalogEntry(
      id: 'obj_atril',
      atlasId: 'decorations_museum',
      regionName: 'museum_21',
      category: 'lectern',
      defaultScaleRatio: 0.74,
    ));
    register(const DecorationCatalogEntry(
      id: 'obj_silla_terciopelo',
      atlasId: 'decorations_museum',
      regionName: 'museum_24',
      category: 'seating',
      defaultScaleRatio: 0.75,
    ));
    register(const DecorationCatalogEntry(
      id: 'obj_columna',
      atlasId: 'decorations_museum',
      regionName: 'museum_31',
      category: 'column',
      defaultScaleRatio: 0.74,
    ));

    // 3. Mansión Clásica / Salón / Comedor (furniture_library — perspectiva 3/4 frontal coherente)
    register(const DecorationCatalogEntry(
      id: 'obj_sillon',
      atlasId: 'furniture_library',
      regionName: 'library_13',
      category: 'armchair',
      defaultScaleRatio: 0.72,
    ));
    register(const DecorationCatalogEntry(
      id: 'obj_aparador',
      atlasId: 'furniture_library',
      regionName: 'library_24',
      category: 'sideboard',
      defaultScaleRatio: 0.75,
    ));

    // Nota: 'obj_anfora', 'obj_caballete' y 'obj_mesa_cultivo' mantienen su representación
    // vectorial dedicada en ArchitecturalFurnitureRenderer.
  }

  /// Registra una nueva entrada en el catálogo de decoración.
  void register(DecorationCatalogEntry entry) {
    _entries[entry.id] = entry;
  }

  /// Obtiene una entrada del catálogo por su ID.
  DecorationCatalogEntry? getEntry(String id) => _entries[id];

  /// Verifica si existe una entrada con el ID especificado.
  bool hasEntry(String id) => _entries.containsKey(id);

  /// Lista de todas las entradas registradas.
  List<DecorationCatalogEntry> get allEntries => _entries.values.toList();

  /// Intenta resolver una entrada de decoración para un identificador de objeto.
  DecorationCatalogEntry? findEntryForDecoration(String objectId) {
    if (hasEntry(objectId)) {
      return getEntry(objectId);
    }
    return null;
  }
}
