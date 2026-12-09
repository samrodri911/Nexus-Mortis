import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_constraint.dart';
import 'package:nexus_mortis/game/clues/models/spatial_relation.dart';
import 'package:nexus_mortis/game/visual/models/furniture_type.dart';

/// Formatea tarjetas de pistas en lenguaje natural en español pulido, canónico y temático.
class ClueTextFormatter {
  const ClueTextFormatter();

  /// Texto canónico oficial para la tarjeta de la víctima.
  static const String canonicalVictimText =
      'La víctima. Estaba a solas con el asesino.';

  /// Genera la redacción en español para una tarjeta de pista estructurada.
  String format({
    required SpatialClueData clue,
    required Map<String, String> suspectNames,
    required Map<String, String> objectNames,
    required Map<String, String> zoneNames,
    required String victimId,
  }) {
    if (clue.suspectId == victimId ||
        clue.suspectId == 'victim' ||
        clue.isVictimCard) {
      return canonicalVictimText;
    }

    final subject = _resolveSubjectName(clue.suspectId, suspectNames, victimId);
    final constraints = clue.activeConstraints;

    if (constraints.isEmpty) {
      return '$subject estuvo en la escena.';
    }

    if (constraints.length == 1) {
      return _formatSingleConstraint(
        subject,
        constraints.first,
        suspectNames,
        objectNames,
        zoneNames,
        victimId,
      );
    }

    if (constraints.length == 2) {
      return _formatDualConstraints(
        subject,
        constraints[0],
        constraints[1],
        suspectNames,
        objectNames,
        zoneNames,
        victimId,
      );
    }

    final parts = constraints
        .map((c) => _constraintPhrase(
              c,
              suspectNames,
              objectNames,
              zoneNames,
              victimId,
            ))
        .toList();
    final joined = '${parts.sublist(0, parts.length - 1).join(', ')} y ${parts.last}';
    return '$subject $joined.';
  }

  String _formatSingleConstraint(
    String subject,
    SpatialConstraint c,
    Map<String, String> suspectNames,
    Map<String, String> objectNames,
    Map<String, String> zoneNames,
    String victimId,
  ) {
    final phrase = _constraintPhrase(
      c,
      suspectNames,
      objectNames,
      zoneNames,
      victimId,
    );
    return '$subject $phrase.';
  }

  String _formatDualConstraints(
    String subject,
    SpatialConstraint c1,
    SpatialConstraint c2,
    Map<String, String> suspectNames,
    Map<String, String> objectNames,
    Map<String, String> zoneNames,
    String victimId,
  ) {
    if (c1.relation == SpatialRelation.inZone &&
        c2.relation != SpatialRelation.inZone) {
      final zone = _resolveZoneName(c1.targetId, zoneNames);
      final p2 = _constraintPhrase(
        c2,
        suspectNames,
        objectNames,
        zoneNames,
        victimId,
      );
      final connector = p2.startsWith('no ') ? ', pero ' : ' y ';
      return '$subject se encontraba en $zone$connector$p2.';
    }
    if (c2.relation == SpatialRelation.inZone &&
        c1.relation != SpatialRelation.inZone) {
      final zone = _resolveZoneName(c2.targetId, zoneNames);
      final p1 = _constraintPhrase(
        c1,
        suspectNames,
        objectNames,
        zoneNames,
        victimId,
      );
      final connector = p1.startsWith('no ') ? ', pero ' : ' y ';
      return '$subject se encontraba en $zone$connector$p1.';
    }

    final p1 = _constraintPhrase(
      c1,
      suspectNames,
      objectNames,
      zoneNames,
      victimId,
    );
    final p2 = _constraintPhrase(
      c2,
      suspectNames,
      objectNames,
      zoneNames,
      victimId,
    );
    return '$subject $p1 y $p2.';
  }

  String _constraintPhrase(
    SpatialConstraint c,
    Map<String, String> suspectNames,
    Map<String, String> objectNames,
    Map<String, String> zoneNames,
    String victimId,
  ) {
    switch (c.relation) {
      case SpatialRelation.inZone:
        final zone = _resolveZoneName(c.targetId, zoneNames);
        return 'se encontraba en $zone';

      case SpatialRelation.notInZone:
        final zone = _resolveZoneName(c.targetId, zoneNames);
        return 'no estaba en $zone';

      case SpatialRelation.adjacentTo:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba junto ${_prepA(target)}';

      case SpatialRelation.notAdjacentTo:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'no estaba junto ${_prepA(target)}';

      case SpatialRelation.leftOf:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba al oeste ${_prepDe(target)}';

      case SpatialRelation.rightOf:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba al este ${_prepDe(target)}';

      case SpatialRelation.above:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba al norte ${_prepDe(target)}';

      case SpatialRelation.below:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba al sur ${_prepDe(target)}';

      case SpatialRelation.sameRow:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba en la misma fila que $target';

      case SpatialRelation.sameColumn:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba en la misma columna que $target';

      case SpatialRelation.differentRow:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba en una fila distinta ${_differentAxisRef(target)}';

      case SpatialRelation.differentColumn:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba en una columna distinta ${_differentAxisRef(target)}';

      case SpatialRelation.immediatelyNorthOf:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba inmediatamente al norte ${_prepDe(target)}';

      case SpatialRelation.immediatelySouthOf:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba inmediatamente al sur ${_prepDe(target)}';

      case SpatialRelation.immediatelyEastOf:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba inmediatamente al este ${_prepDe(target)}';

      case SpatialRelation.immediatelyWestOf:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba inmediatamente al oeste ${_prepDe(target)}';

      case SpatialRelation.diagonallyAdjacentTo:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba en diagonal junto ${_prepA(target)}';

      case SpatialRelation.differentZoneFrom:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba en una estancia distinta a la ${_prepDe(target)}';

      case SpatialRelation.northRowOf:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba en una fila más al norte que $target';

      case SpatialRelation.southRowOf:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba en una fila más al sur que $target';

      case SpatialRelation.westColOf:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba en una columna más al oeste que $target';

      case SpatialRelation.eastColOf:
        final target =
            _resolveTargetName(c.targetId, suspectNames, objectNames, victimId);
        return 'estaba en una columna más al este que $target';
    }
  }

  /// Contrae `a + el -> al` respetando los artículos definidos `la`, `los`, `las` y nombres propios.
  static String prepA(String target) {
    if (target.startsWith('el ')) {
      return 'al ${target.substring(3)}';
    }
    return 'a $target';
  }

  /// Contrae `de + el -> del` respetando los artículos definidos `la`, `los`, `las` y nombres propios.
  static String prepDe(String target) {
    if (target.startsWith('el ')) {
      return 'del ${target.substring(3)}';
    }
    return 'de $target';
  }

  String _prepA(String target) => prepA(target);

  String _prepDe(String target) => prepDe(target);

  /// Formatea referencias comparativas en `differentRow` / `differentColumn`
  /// ("a la del Escritorio", "a la de la Cama", "a la de Juan").
  String _differentAxisRef(String target) {
    return 'a la ${_prepDe(target)}';
  }

  String _resolveSubjectName(
    String id,
    Map<String, String> suspectNames,
    String victimId,
  ) {
    if (id == victimId || id == 'victim') {
      return 'La víctima';
    }
    return suspectNames[id] ?? id;
  }

  String _resolveTargetName(
    String id,
    Map<String, String> suspectNames,
    Map<String, String> objectNames,
    String victimId,
  ) {
    if (id == victimId || id == 'victim') {
      return 'la víctima';
    }
    if (objectNames.containsKey(id)) {
      final name = objectNames[id]!;
      return withArticle(name);
    }
    final canonicalFurniture = FurnitureType.fromLogicalId(id);
    if (canonicalFurniture != null) {
      return canonicalFurniture.spanishNameWithArticle;
    }
    if (suspectNames.containsKey(id)) {
      return suspectNames[id]!;
    }
    return id;
  }

  String _resolveZoneName(String zoneId, Map<String, String> zoneNames) {
    final rawName = zoneNames[zoneId] ?? zoneId;
    return withArticle(rawName);
  }

  static const Set<String> _feminineHeadWords = {
    'fuente',
    'estatua',
    'cama',
    'silla',
    'mesa',
    'caja',
    'lámpara',
    'lampara',
    'biblioteca',
    'galería',
    'galeria',
    'bóveda',
    'boveda',
    'cúpula',
    'cupula',
    'sala',
    'terraza',
    'rosaleda',
    'cámara',
    'camara',
    'bodega',
    'orquídea',
    'orquidea',
    'puerta',
    'ventana',
    'mansión',
    'mansion',
    'oficina',
    'habitación',
    'habitacion',
    'platea',
    'cocina',
    'estufa',
    'nevera',
    'maceta',
    'planta',
    'recepción',
    'recepcion',
    'exposición',
    'exposicion',
    'cripta',
    'capilla',
    'armería',
    'armeria',
    'alcoba',
  };

  static const Set<String> _masculineHeadWords = {
    'salón',
    'salon',
    'pabellón',
    'pabellon',
    'balcón',
    'balcon',
    'sillón',
    'sillon',
    'jarrón',
    'jarron',
    'portón',
    'porton',
    'camarín',
    'camarin',
    'foso',
    'escenario',
    'vestíbulo',
    'vestibulo',
    'comedor',
    'dormitorio',
    'despacho',
    'orquideario',
    'huerto',
    'cobertizo',
    'vivero',
    'estanque',
    'taller',
    'archivo',
    'librero',
    'escritorio',
    'armario',
    'reloj',
    'cuadro',
    'atril',
    'baúl',
    'baul',
    'aparador',
    'sarcófago',
    'sarcofago',
    'pedestal',
    'banco',
    'arbusto',
    'sofá',
    'sofa',
    'mapa',
    'problema',
  };

  static const Set<String> _pluralMasculineNames = {
    'palcos',
    'camerinos',
  };

  static const Set<String> _pluralFeminineNames = {
    'bambalinas',
    'cocheras',
    'caballerizas',
    'galerías',
    'galerias',
  };

  /// Antepone el artículo definido español correcto respetando núcleo nominal,
  /// compuestos femeninos (`la Sala de Juegos`) y plurales (`los Palcos`, `los Camerinos`).
  static String withArticle(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return trimmed;

    final lower = trimmed.toLowerCase();
    if (lower.startsWith('el ') ||
        lower.startsWith('la ') ||
        lower.startsWith('los ') ||
        lower.startsWith('las ')) {
      return trimmed;
    }

    if (_pluralMasculineNames.contains(lower)) {
      return 'los $trimmed';
    }
    if (_pluralFeminineNames.contains(lower)) {
      return 'las $trimmed';
    }

    final headWord = lower.split(RegExp(r'\s+')).first;
    if (_masculineHeadWords.contains(headWord)) {
      return 'el $trimmed';
    }
    if (_feminineHeadWords.contains(headWord) ||
        (headWord.endsWith('a') && !headWord.endsWith('ma')) ||
        headWord.endsWith('ción') ||
        headWord.endsWith('sión') ||
        headWord.endsWith('dad') ||
        headWord.endsWith('tad')) {
      return 'la $trimmed';
    }

    return 'el $trimmed';
  }
}
