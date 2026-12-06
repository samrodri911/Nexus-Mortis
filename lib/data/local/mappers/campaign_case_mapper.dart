import 'package:isar/isar.dart';
import 'package:nexus_mortis/data/local/models/campaign_case_entity.dart';
import 'package:nexus_mortis/data/models/campaign_case_record.dart';

/// Mapeador entre [CampaignCaseRecord] (agnóstico de motor) y [CampaignCaseEntity] (Isar).
class CampaignCaseMapper {
  CampaignCaseMapper._();

  static CampaignCaseRecord toRecord(CampaignCaseEntity entity) {
    return CampaignCaseRecord(
      caseId: entity.caseId,
      caseIndex: entity.caseIndex,
      title: entity.title,
      description: entity.description,
      difficulty: entity.difficulty,
      difficultyScore: entity.difficultyScore,
      seed: entity.seed,
      rows: entity.rows,
      columns: entity.columns,
      suspects: entity.suspects,
      objects: entity.objects,
      caseJson: entity.caseJson,
      requiredCaseId: entity.requiredCaseId,
    );
  }

  static CampaignCaseEntity toEntity(
    CampaignCaseRecord record, {
    Id? existingId,
  }) {
    final entity = CampaignCaseEntity()
      ..id = existingId ?? Isar.autoIncrement
      ..caseId = record.caseId
      ..caseIndex = record.caseIndex
      ..title = record.title
      ..description = record.description
      ..difficulty = record.difficulty
      ..difficultyScore = record.difficultyScore
      ..seed = record.seed
      ..rows = record.rows
      ..columns = record.columns
      ..suspects = record.suspects
      ..objects = record.objects
      ..caseJson = record.caseJson
      ..requiredCaseId = record.requiredCaseId;
    return entity;
  }
}
