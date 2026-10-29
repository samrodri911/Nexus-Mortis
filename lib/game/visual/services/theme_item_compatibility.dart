import 'package:nexus_mortis/game/puzzles/models/zone_theme.dart';
import 'package:nexus_mortis/game/visual/models/room_archetype.dart';

/// Servicio centralizado de compatibilidad temática para mobiliario y decoraciones.
///
/// **Única fuente de verdad** para determinar qué elementos decorativos ambientales
/// son válidos o prohibidos en cada habitación según su identidad, arquetipo y temática.
///
/// **REGLAS ARQUITECTÓNICAS ESTRICTAS**:
/// 1. Controla **exclusivamente** elementos de decoración ambiental visual.
/// 2. **NUNCA** filtra, altera ni sustituye objetos lógicos (`PlacedObjectData` en `CaseData`),
///    los cuales son sagrados para la deducción del puzzle.
/// 3. Precedencia:
///    Identidad específica de la habitación > Arquetipo ([RoomArchetype]) > Temática general ([ZoneTheme]).
/// 4. Si una habitación no dispone de suficientes elementos compatibles, retorna menos
///    o ninguno. **Bajo ninguna circunstancia recurre a fallbacks de otra temática.**
/// 5. Evita ambigüedades con objetos lógicos del caso para que el jugador nunca
///    confunda una decoración visual con un objeto relevante para una pista.
class ThemeItemCompatibility {
  const ThemeItemCompatibility._();

  /// Normaliza una cadena removiendo tildes, espacios y convirtiendo a minúsculas
  /// para comparaciones robustas e insensibles a mayúsculas/variaciones.
  static String normalize(String input) {
    var s = input.trim().toLowerCase();
    const withDiacritics = 'áàäâãéèëêíìïîóòöôõúùüûñ';
    const withoutDiacritics = 'aaaaaeeeeiiiiooooouuuun';
    for (int i = 0; i < withDiacritics.length; i++) {
      s = s.replaceAll(withDiacritics[i], withoutDiacritics[i]);
    }
    return s;
  }

  /// Retorna la lista ordenada de elementos decorativos permitidos y compatibles
  /// con la habitación especificada.
  ///
  /// Si no hay elementos compatibles, retorna una lista vacía.
  static List<String> getCompatibleDecorations({
    required String zoneName,
    ZoneTheme? theme,
    RoomArchetype? archetype,
  }) {
    final normName = normalize(zoneName);

    // 1. Prioridad: Identidad específica de la habitación
    // --- Jardín Botánico / Exterior / Cultivo ---
    if (_isBotanicalRoom(normName, theme, archetype)) {
      if (normName.contains('rosaleda') || normName.contains('orquid') || normName.contains('vivero')) {
        return const ['obj_maceta', 'obj_banco', 'obj_arbusto', 'obj_anfora'];
      }
      if (normName.contains('tropical')) {
        return const ['obj_maceta', 'obj_fuente', 'obj_banco', 'obj_arbusto'];
      }
      if (normName.contains('estanque') || normName.contains('loto')) {
        return const ['obj_fuente', 'obj_banco', 'obj_anfora', 'obj_estatua'];
      }
      if (normName.contains('huerto') || normName.contains('cobertizo')) {
        return const ['obj_mesa_cultivo', 'obj_banco', 'obj_baul', 'obj_maceta'];
      }
      return const ['obj_maceta', 'obj_fuente', 'obj_banco', 'obj_arbusto', 'obj_estatua', 'obj_anfora'];
    }

    // --- Museo / Archivo Histórico ---
    if (_isMuseumRoom(normName, theme, archetype)) {
      if (normName.contains('egipcia')) {
        return const ['obj_sarcofago', 'obj_anfora', 'obj_pedestal'];
      }
      if (normName.contains('galer') || normName.contains('arte')) {
        return const ['obj_caballete', 'obj_vitrina', 'obj_estatua'];
      }
      if (normName.contains('boveda')) {
        return const ['obj_vitrina', 'obj_baul', 'obj_pedestal'];
      }
      if (normName.contains('archivo')) {
        return const ['obj_librero', 'obj_vitrina', 'obj_baul'];
      }
      if (normName.contains('restaura') || normName.contains('taller')) {
        return const ['obj_caballete', 'obj_baul', 'obj_pedestal'];
      }
      return const ['obj_pedestal', 'obj_anfora', 'obj_vitrina', 'obj_estatua'];
    }

    // --- Teatro / Ópera ---
    if (_isTheaterRoom(normName, theme, archetype)) {
      if (normName.contains('escenario')) {
        return const ['obj_atril', 'obj_foco', 'obj_pedestal'];
      }
      if (normName.contains('palco') || normName.contains('platea')) {
        return const ['obj_silla_terciopelo', 'obj_columna', 'obj_lampara'];
      }
      if (normName.contains('foso') || normName.contains('orquesta')) {
        return const ['obj_atril', 'obj_silla_terciopelo'];
      }
      if (normName.contains('camerino')) {
        return const ['obj_silla_terciopelo', 'obj_armario', 'obj_lampara'];
      }
      if (normName.contains('ensayo')) {
        return const ['obj_atril', 'obj_silla_terciopelo', 'obj_librero'];
      }
      return const ['obj_columna', 'obj_estatua', 'obj_silla_terciopelo'];
    }

    // --- Mansión Clásica / Arquetipos Interiores ---
    if (normName.contains('biblio') || normName.contains('despacho') || archetype == RoomArchetype.library) {
      return const ['obj_librero', 'obj_lampara', 'obj_sillon', 'obj_estatua', 'obj_maceta'];
    }
    if (normName.contains('salon') || archetype == RoomArchetype.lounge) {
      return const ['obj_sillon', 'obj_reloj', 'obj_estatua', 'obj_maceta', 'obj_pedestal'];
    }
    if (normName.contains('comedor')) {
      return const ['obj_aparador', 'obj_reloj', 'obj_estatua', 'obj_maceta'];
    }
    if (normName.contains('cocina') || archetype == RoomArchetype.kitchen) {
      return const ['obj_aparador', 'obj_baul'];
    }
    if (normName.contains('dormitorio') || normName.contains('cuarto') || archetype == RoomArchetype.bedroom) {
      return const ['obj_sillon', 'obj_lampara', 'obj_reloj', 'obj_maceta'];
    }
    if (normName.contains('juego')) {
      return const ['obj_sillon', 'obj_reloj', 'obj_estatua', 'obj_baul'];
    }
    if (normName.contains('vestibulo') || archetype == RoomArchetype.hall) {
      return const ['obj_estatua', 'obj_reloj', 'obj_columna', 'obj_maceta', 'obj_pedestal'];
    }

    // Default sobrio para Mansión / Habitaciones interiores clásicas
    return const ['obj_sillon', 'obj_reloj', 'obj_estatua', 'obj_maceta'];
  }

  /// Comprueba si un objeto decorativo está explícitamente prohibido en una habitación.
  static bool isItemForbidden(
    String objectId, {
    required String zoneName,
    ZoneTheme? theme,
    RoomArchetype? archetype,
  }) {
    final normName = normalize(zoneName);
    final normObj = normalize(objectId);

    // Regla 1: Jardín / Invernadero / Botánico
    // Prohibidos explícitos: cama, escritorio de oficina, cuadro de pared, reloj de péndulo,
    // sofás/sillones de salón, electrodomésticos de cocina.
    if (_isBotanicalRoom(normName, theme, archetype)) {
      if (normObj.contains('cama') || normObj.contains('bed')) return true;
      if (normObj.contains('escritorio') || normObj.contains('desk')) return true;
      if (normObj.contains('cuadro') || normObj.contains('painting')) return true;
      if (normObj.contains('reloj') || normObj.contains('clock')) return true;
      if (normObj.contains('sillon') || normObj.contains('sofa')) return true;
      if (normObj.contains('nevera') || normObj.contains('fregadero') || normObj.contains('aparador')) return true;
    }

    // Regla 2: Museo / Archivo
    // Prohibidos: camas, electrodomésticos, fuentes de parque, sofás domésticos.
    if (_isMuseumRoom(normName, theme, archetype)) {
      if (normObj.contains('cama') || normObj.contains('bed')) return true;
      if (normObj.contains('nevera') || normObj.contains('fregadero')) return true;
      if (normObj.contains('sillon')) return true;
    }

    // Regla 3: Teatro / Ópera
    // Prohibidos: camas (fuera de atrezzo no usado), neveras, fuentes de jardín.
    if (_isTheaterRoom(normName, theme, archetype)) {
      if (normObj.contains('cama') || normObj.contains('bed')) return true;
      if (normObj.contains('nevera') || normObj.contains('fregadero')) return true;
    }

    // Regla 4: Mansión Clásica
    // Prohibidos: sarcófagos, atriles, focos de teatro escénico.
    if (_isMansionRoom(normName, theme, archetype)) {
      if (normObj.contains('sarcofago')) return true;
      if (normObj.contains('atril') || normObj.contains('foco')) return true;
    }

    return false;
  }

  /// Comprueba si un ID decorativo puede confundirse con algún objeto lógico del caso.
  ///
  /// Si un objeto lógico activo (ej. una silla o cama necesaria para una pista)
  /// comparte familia visual o semántica con una posible decoración, la decoración
  /// debe ser descartada para evitar ambigüedades al jugador.
  static bool isAmbiguousWithLogicalObjects(
    String decorId,
    Set<String> activeLogicalObjectIds,
  ) {
    if (activeLogicalObjectIds.isEmpty) return false;
    final decor = normalize(decorId);

    for (final logicalId in activeLogicalObjectIds) {
      final log = normalize(logicalId);

      // 1. Coincidencia directa
      if (decor == log) return true;

      // 2. Familia sillas / sillones
      if ((log.contains('silla') || log.contains('chair')) &&
          (decor.contains('silla') || decor.contains('sillon'))) {
        return true;
      }
      // 3. Familia mesas / escritorios
      if ((log.contains('mesa') || log.contains('table') || log.contains('escritorio') || log.contains('desk')) &&
          (decor.contains('mesa') || decor.contains('escritorio') || decor.contains('desk'))) {
        return true;
      }
      // 4. Familia armarios / roperos / aparadores
      if ((log.contains('armario') || log.contains('wardrobe') || log.contains('closet')) &&
          (decor.contains('armario') || decor.contains('aparador'))) {
        return true;
      }
      // 5. Familia estantes / libreros
      if ((log.contains('librero') || log.contains('bookshelf') || log.contains('estant')) &&
          (decor.contains('librero') || decor.contains('estante') || decor.contains('estant'))) {
        return true;
      }
      // 6. Familia lámparas / focos
      if ((log.contains('lampara') || log.contains('lamp')) &&
          (decor.contains('lampara') || decor.contains('foco'))) {
        return true;
      }
      // 7. Familia cajas / baúles
      if ((log.contains('caja') || log.contains('box')) &&
          (decor.contains('caja') || decor.contains('baul'))) {
        return true;
      }
      // 8. Familia camas
      if ((log.contains('cama') || log.contains('bed')) && decor.contains('cama')) {
        return true;
      }
      // 9. Familia fuentes
      if ((log.contains('fuente') || log.contains('fountain')) && decor.contains('fuente')) {
        return true;
      }
      // 10. Familia estatuas
      if ((log.contains('estatua') || log.contains('statue')) && decor.contains('estatua')) {
        return true;
      }
      // 11. Familia plantas (maceta / arbusto comparten silueta vectorial)
      if ((log.contains('maceta') || log.contains('planta') || log.contains('plant') || log.contains('arbusto')) &&
          (decor.contains('maceta') || decor.contains('planta') || decor.contains('arbusto'))) {
        return true;
      }
      // 12. Familia relojes
      if ((log.contains('reloj') || log.contains('clock')) && decor.contains('reloj')) {
        return true;
      }
    }
    return false;
  }

  // --- Helpers de clasificación temática ---

  static bool _isBotanicalRoom(String normName, ZoneTheme? theme, RoomArchetype? archetype) {
    if (archetype == RoomArchetype.garden) return true;
    if (theme == ZoneTheme.botanicalGarden) return true;
    return normName.contains('jard') ||
        normName.contains('botan') ||
        normName.contains('inverna') ||
        normName.contains('rosaleda') ||
        normName.contains('orquid') ||
        normName.contains('tropical') ||
        normName.contains('vivero') ||
        normName.contains('estanque') ||
        normName.contains('loto') ||
        normName.contains('huerto') ||
        normName.contains('cenador') ||
        normName.contains('terraza') ||
        normName.contains('patio');
  }

  static bool _isMuseumRoom(String normName, ZoneTheme? theme, RoomArchetype? archetype) {
    if (archetype == RoomArchetype.gallery || archetype == RoomArchetype.storage) return true;
    if (theme == ZoneTheme.museumArchive) return true;
    return normName.contains('museo') ||
        normName.contains('galer') ||
        normName.contains('boveda') ||
        normName.contains('egipcia') ||
        normName.contains('archivo') ||
        normName.contains('reliquia') ||
        normName.contains('clasic');
  }

  static bool _isTheaterRoom(String normName, ZoneTheme? theme, RoomArchetype? archetype) {
    if (archetype == RoomArchetype.stage ||
        archetype == RoomArchetype.orchestraPit ||
        archetype == RoomArchetype.workshop) {
      return true;
    }
    if (theme == ZoneTheme.theaterOpera) return true;
    return normName.contains('teatro') ||
        normName.contains('escenario') ||
        normName.contains('palco') ||
        normName.contains('platea') ||
        normName.contains('camerino') ||
        normName.contains('foso') ||
        normName.contains('orquesta') ||
        normName.contains('ensayo');
  }

  static bool _isMansionRoom(String normName, ZoneTheme? theme, RoomArchetype? archetype) {
    if (theme == ZoneTheme.classicMansion) return true;
    return archetype == RoomArchetype.library ||
        archetype == RoomArchetype.kitchen ||
        archetype == RoomArchetype.bedroom ||
        archetype == RoomArchetype.lounge ||
        archetype == RoomArchetype.hall;
  }
}
