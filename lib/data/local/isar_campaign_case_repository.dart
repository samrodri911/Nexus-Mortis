import 'package:flutter/foundation.dart' show debugPrint;
import 'package:isar/isar.dart';
import 'package:nexus_mortis/data/local/mappers/campaign_case_mapper.dart';
import 'package:nexus_mortis/data/local/models/campaign_case_entity.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/models/campaign_case_record.dart';
import 'package:nexus_mortis/data/repositories/campaign_case_repository.dart';

class IsarCampaignCaseRepository implements CampaignCaseRepository {
  IsarCampaignCaseRepository(this._isar);

  final Isar _isar;

  @override
  Future<List<CampaignCaseRecord>> getAllCases() async {
    try {
      final entities =
          await _isar.campaignCaseEntitys.where().sortByCaseIndex().findAll();
      return entities.map(CampaignCaseMapper.toRecord).toList();
    } catch (e, st) {
      debugPrint('[IsarCampaignCaseRepository.getAllCases] $e\n$st');
      throw StorageException(
        operation: 'getAllCases',
        message: 'No se pudieron leer los expedientes guardados.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> saveCases(List<CampaignCaseRecord> cases) async {
    try {
      await _isar.writeTxn(() async {
        final entities = <CampaignCaseEntity>[];
        for (final record in cases) {
          final existing = await _isar.campaignCaseEntitys
              .filter()
              .caseIdEqualTo(record.caseId)
              .findFirst();
          entities.add(
            CampaignCaseMapper.toEntity(record, existingId: existing?.id),
          );
        }
        await _isar.campaignCaseEntitys.putAll(entities);
      });
    } catch (e, st) {
      debugPrint('[IsarCampaignCaseRepository.saveCases] $e\n$st');
      throw StorageException(
        operation: 'saveCases',
        message: 'No se pudieron guardar los expedientes de campaña.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<CampaignCaseRecord?> getCaseById(String caseId) async {
    try {
      final entity = await _isar.campaignCaseEntitys
          .filter()
          .caseIdEqualTo(caseId)
          .findFirst();
      return entity != null ? CampaignCaseMapper.toRecord(entity) : null;
    } catch (e, st) {
      debugPrint('[IsarCampaignCaseRepository.getCaseById] $e\n$st');
      throw StorageException(
        operation: 'getCaseById',
        message: 'No se pudo leer el expediente solicitado.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _isar.writeTxn(() async {
        await _isar.campaignCaseEntitys.clear();
      });
    } catch (e, st) {
      debugPrint('[IsarCampaignCaseRepository.clear] $e\n$st');
      throw StorageException(
        operation: 'clearCampaignCases',
        message: 'No se pudieron limpiar los expedientes de campaña.',
        cause: e,
        stackTrace: st,
      );
    }
  }
}
