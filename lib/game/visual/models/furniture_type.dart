import 'package:nexus_mortis/game/clues/models/object_data.dart';

/// Tipo canónico y fuertemente tipado de mueble u objeto de escenario en Nexus Mortis.
///
/// Actúa como única fuente de verdad para vincular:
/// - Identificador lógico del caso ([logicalId], p. ej. `'obj_librero'`).
/// - Identificador de entrada en el catálogo de sprites ([catalogEntryId], p. ej. `'bookshelf_01'`),
///   o `null` cuando el tipo utiliza explícitamente fallback vectorial ([usesVectorFallback]).
/// - Nombre localizado en español empleado en las pistas ([spanishName], p. ej. `'Librero'`).
enum FurnitureType {
  bed(
    logicalId: 'obj_cama',
    spanishName: 'Cama',
    isFeminine: true,
    catalogEntryId: 'bed_01',
  ),
  chair(
    logicalId: 'obj_silla',
    spanishName: 'Silla',
    isFeminine: true,
    catalogEntryId: 'chair_01',
  ),
  table(
    logicalId: 'obj_mesa',
    spanishName: 'Mesa',
    isFeminine: true,
    catalogEntryId: 'table_01',
  ),
  desk(
    logicalId: 'obj_escritorio',
    spanishName: 'Escritorio',
    isFeminine: false,
    catalogEntryId: 'desk_01',
  ),
  bookcase(
    logicalId: 'obj_librero',
    spanishName: 'Librero',
    isFeminine: false,
    catalogEntryId: 'bookshelf_01',
  ),
  box(
    logicalId: 'obj_caja',
    spanishName: 'Caja',
    isFeminine: true,
    catalogEntryId: 'box_01',
  ),
  lamp(
    logicalId: 'obj_lampara',
    spanishName: 'Lámpara',
    isFeminine: true,
    catalogEntryId: null, // Sin sprite en atlas actuales -> fallback vectorial _renderLamp
  ),
  wardrobe(
    logicalId: 'obj_armario',
    spanishName: 'Armario',
    isFeminine: false,
    catalogEntryId: 'wardrobe_01',
  ),
  plant(
    logicalId: 'obj_maceta',
    spanishName: 'Maceta',
    isFeminine: true,
    catalogEntryId: 'plant_01',
  ),
  fountain(
    logicalId: 'obj_fuente',
    spanishName: 'Fuente',
    isFeminine: true,
    catalogEntryId: 'fountain_01',
  ),
  statue(
    logicalId: 'obj_estatua',
    spanishName: 'Estatua',
    isFeminine: true,
    catalogEntryId: 'statue_01',
  ),
  clock(
    logicalId: 'obj_reloj',
    spanishName: 'Reloj',
    isFeminine: false,
    catalogEntryId: null, // Sin sprite en atlas actuales -> fallback vectorial _renderClock
  ),
  painting(
    logicalId: 'obj_cuadro',
    spanishName: 'Cuadro',
    isFeminine: false,
    catalogEntryId: 'painting_01',
  ),
  roundTable(
    logicalId: 'obj_mesa_redonda',
    spanishName: 'Mesa redonda',
    isFeminine: true,
    catalogEntryId: 'table_round_01',
  ),
  cabinet(
    logicalId: 'obj_alacena',
    spanishName: 'Alacena',
    isFeminine: true,
    catalogEntryId: 'cabinet_01',
  ),
  refrigerator(
    logicalId: 'obj_nevera',
    spanishName: 'Nevera',
    isFeminine: true,
    catalogEntryId: 'refrigerator_01',
  ),
  stove(
    logicalId: 'obj_estufa',
    spanishName: 'Estufa',
    isFeminine: true,
    catalogEntryId: 'stove_01',
  ),
  sink(
    logicalId: 'obj_fregadero',
    spanishName: 'Fregadero',
    isFeminine: false,
    catalogEntryId: 'sink_01',
  );

  const FurnitureType({
    required this.logicalId,
    required this.spanishName,
    required this.isFeminine,
    required this.catalogEntryId,
  });

  /// Identificador lógico canónico empleado en [ObjectData] y [PlacedObjectData].
  final String logicalId;

  /// Nombre visible en español utilizado por el generador y formateador de pistas.
  final String spanishName;

  /// Género gramatical en español para artículos ('la Cama' vs 'el Librero').
  final bool isFeminine;

  /// Identificador de la entrada en [FurnitureCatalog], o `null` si usa fallback vectorial.
  final String? catalogEntryId;

  /// Indica si este tipo debe dibujarse mediante [ArchitecturalFurnitureRenderer]
  /// por no disponer de un sprite verificado en los atlas actuales.
  bool get usesVectorFallback => catalogEntryId == null;

  /// Nombre en español precedido por su artículo determinado ('la Cama', 'el Escritorio').
  String get spanishNameWithArticle => '${isFeminine ? "la" : "el"} $spanishName';

  /// Construye la instancia canónica de [ObjectData] para este tipo.
  ObjectData toObjectData() => ObjectData(id: logicalId, name: spanishName);

  /// Resuelve un [FurnitureType] por coincidencia exacta de [logicalId].
  static FurnitureType? fromLogicalId(String id) {
    final normalized = id.trim().toLowerCase();
    for (final type in FurnitureType.values) {
      if (type.logicalId == normalized) {
        return type;
      }
    }
    return null;
  }

  /// Resuelve un [FurnitureType] por coincidencia exacta de [catalogEntryId].
  static FurnitureType? fromCatalogEntryId(String entryId) {
    final normalized = entryId.trim().toLowerCase();
    for (final type in FurnitureType.values) {
      if (type.catalogEntryId == normalized) {
        return type;
      }
    }
    return null;
  }

  /// Resuelve de forma determinista el [FurnitureType] a partir de un identificador
  /// lógico, ID de catálogo o etiqueta opcional.
  ///
  /// Excluye explícitamente identificadores compuestos de decoración ambiental
  /// (como `'obj_mesa_cultivo'`, `'mesa_noche'` o `'obj_silla_terciopelo'`) para
  /// evitar que una decoración adquiera la identidad de un objeto lógico.
  static FurnitureType? tryParse(String objectId, {String? label}) {
    final cleanId = objectId.trim().toLowerCase();
    if (cleanId.isEmpty && (label == null || label.trim().isEmpty)) {
      return null;
    }

    // 1. Coincidencia exacta por ID lógico canónico
    final byLogical = fromLogicalId(cleanId);
    if (byLogical != null) return byLogical;

    // 2. Coincidencia exacta por ID de entrada de catálogo
    final byCatalog = fromCatalogEntryId(cleanId);
    if (byCatalog != null) return byCatalog;

    // 3. Descartar objetos decorativos compuestos que no equivalen a tipos lógicos base
    final combined = _normalize('$cleanId ${label ?? ''}');
    if (combined.contains('cultivo') ||
        combined.contains('noche') ||
        combined.contains('terciopelo') ||
        combined.contains('velvet')) {
      return null;
    }

    // 4. Resolución semántica sin ambigüedad entre tipos
    if (combined.contains('escritorio') || combined.contains('desk')) {
      return FurnitureType.desk;
    }
    if (combined.contains('librero') ||
        combined.contains('bookshelf') ||
        combined.contains('bookcase') ||
        combined.contains('estanteria') ||
        combined.contains('estante')) {
      return FurnitureType.bookcase;
    }
    if (combined.contains('cama') || combined.contains('bed')) {
      return FurnitureType.bed;
    }
    if (combined.contains('armario') ||
        combined.contains('wardrobe') ||
        combined.contains('closet') ||
        combined.contains('ropero')) {
      return FurnitureType.wardrobe;
    }
    if (combined.contains('silla') || combined.contains('chair')) {
      return FurnitureType.chair;
    }
    if (combined.contains('mesa redonda') || combined.contains('table_round')) {
      return FurnitureType.roundTable;
    }
    if (combined.contains('mesa') || combined.contains('table')) {
      return FurnitureType.table;
    }
    if (combined.contains('caja') ||
        combined.contains('box') ||
        combined.contains('baul') ||
        combined.contains('cofre')) {
      return FurnitureType.box;
    }
    if (combined.contains('lampara') || combined.contains('lamp')) {
      return FurnitureType.lamp;
    }
    if (combined.contains('reloj') || combined.contains('clock')) {
      return FurnitureType.clock;
    }
    if (combined.contains('maceta') ||
        combined.contains('planta') ||
        combined.contains('plant')) {
      return FurnitureType.plant;
    }
    if (combined.contains('fuente') || combined.contains('fountain')) {
      return FurnitureType.fountain;
    }
    if (combined.contains('estatua') || combined.contains('statue')) {
      return FurnitureType.statue;
    }
    if (combined.contains('cuadro') || combined.contains('painting')) {
      return FurnitureType.painting;
    }
    if (combined.contains('nevera') ||
        combined.contains('refrigerator') ||
        combined.contains('frigorifico')) {
      return FurnitureType.refrigerator;
    }
    if (combined.contains('estufa') || combined.contains('stove')) {
      return FurnitureType.stove;
    }
    if (combined.contains('fregadero') ||
        combined.contains('lavabo') ||
        combined.contains('sink')) {
      return FurnitureType.sink;
    }
    if (combined.contains('alacena') || combined.contains('cabinet')) {
      return FurnitureType.cabinet;
    }

    return null;
  }

  static String _normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u');
  }
}
