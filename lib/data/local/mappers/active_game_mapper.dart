import 'dart:convert';

import 'package:nexus_mortis/data/local/mappers/active_game_json_codec.dart';
import 'package:nexus_mortis/data/local/models/active_game_entity.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';

/// Convierte datos entre ActiveGameState (Dominio) y ActiveGameEntity (Isar).
class ActiveGameMapper {
  ActiveGameMapper._();

  static ActiveGameState toDomain(ActiveGameEntity entity) {
    return ActiveGameJsonCodec.decodeStatePayload(
      caseId: entity.caseId,
      savedAt: entity.savedAt,
      stateJson: entity.stateJson,
      proceduralMetadataJson: entity.proceduralMetadataJson,
    );
  }

  static ActiveGameEntity toEntity(ActiveGameState domain) {
    final payload = ActiveGameJsonCodec.encodeStatePayload(domain);

    final entity = ActiveGameEntity()
      ..id = 0
      ..caseId = domain.caseId
      ..stateJson = jsonEncode(payload)
      ..savedAt = domain.savedAt;

    if (domain.proceduralMetadata != null) {
      entity.proceduralMetadataJson = jsonEncode(domain.proceduralMetadata!.toJson());
    }

    return entity;
  }
}
