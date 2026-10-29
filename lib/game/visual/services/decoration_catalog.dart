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
    // Jardín botánico (decorations_garden)
    // garden_09 (23, 170, 114×113): Fuente ornamental circular de piedra de dos niveles.
    register(const DecorationCatalogEntry(
      id: 'obj_fuente',
      atlasId: 'decorations_garden',
      regionName: 'garden_09',
      category: 'fountain',
      defaultScaleRatio: 0.78,
    ));
    // garden_13 (561, 182, 98×88): Banco de piedra tallada para jardín.
    register(const DecorationCatalogEntry(
      id: 'obj_banco',
      atlasId: 'decorations_garden',
      regionName: 'garden_13',
      category: 'bench',
      defaultScaleRatio: 0.72,
    ));
    // garden_11 (299, 173, 102×97): Macetón circular de piedra con plantas.
    register(const DecorationCatalogEntry(
      id: 'obj_maceta',
      atlasId: 'decorations_garden',
      regionName: 'garden_11',
      category: 'plant',
      defaultScaleRatio: 0.72,
    ));
    // garden_06 (688, 33, 95×91): Arbusto florido de rosas.
    register(const DecorationCatalogEntry(
      id: 'obj_arbusto',
      atlasId: 'decorations_garden',
      regionName: 'garden_06',
      category: 'plant',
      defaultScaleRatio: 0.70,
    ));

    // Museo / Archivo (decorations_museum)
    // museum_11 (297, 151, 48×117): Estatua clásica de bronce sobre pedestal.
    register(const DecorationCatalogEntry(
      id: 'obj_estatua',
      atlasId: 'decorations_museum',
      regionName: 'museum_11',
      category: 'statue',
      defaultScaleRatio: 0.76,
    ));
    // museum_01 (17, 13, 94×114): Cuadro clásico con marco dorado.
    register(const DecorationCatalogEntry(
      id: 'obj_cuadro',
      atlasId: 'decorations_museum',
      regionName: 'museum_01',
      category: 'painting',
      defaultScaleRatio: 0.74,
    ));
    // museum_29 (524, 439, 104×100): Sarcófago egipcio de piedra con efigie.
    register(const DecorationCatalogEntry(
      id: 'obj_sarcofago',
      atlasId: 'decorations_museum',
      regionName: 'museum_29',
      category: 'relic',
      defaultScaleRatio: 0.78,
    ));
    // museum_04 (409, 17, 78×105): Pedestal de piedra.
    register(const DecorationCatalogEntry(
      id: 'obj_pedestal',
      atlasId: 'decorations_museum',
      regionName: 'museum_04',
      category: 'pedestal',
      defaultScaleRatio: 0.72,
    ));
    // museum_05 (532, 13, 88×113): Vitrina de cristal sobre base de madera.
    register(const DecorationCatalogEntry(
      id: 'obj_vitrina',
      atlasId: 'decorations_museum',
      regionName: 'museum_05',
      category: 'showcase',
      defaultScaleRatio: 0.75,
    ));
    // Nota: 'obj_anfora', 'obj_caballete' y 'obj_mesa_cultivo' no disponen de sprite
    // individual en los atlas actuales y utilizan su representación vectorial dedicada
    // en ArchitecturalFurnitureRenderer (_renderAmphora, _renderEasel, _renderPottingBench).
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
  ///
  /// Si el identificador coincide con una entrada registrada, la retorna.
  /// De lo contrario retorna `null` para activar el fallback inmediato
  /// a [ArchitecturalFurnitureRenderer].
  DecorationCatalogEntry? findEntryForDecoration(String objectId) {
    if (hasEntry(objectId)) {
      return getEntry(objectId);
    }
    return null;
  }
}
