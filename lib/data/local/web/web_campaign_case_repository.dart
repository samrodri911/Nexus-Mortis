import 'package:flutter/foundation.dart' show debugPrint;
import 'package:idb_shim/idb.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/local/web/web_storage_database.dart';
import 'package:nexus_mortis/data/models/campaign_case_record.dart';
import 'package:nexus_mortis/data/repositories/campaign_case_repository.dart';

/// Implementación IndexedDB de [CampaignCaseRepository] para Flutter Web.
class WebCampaignCaseRepository implements CampaignCaseRepository {
  WebCampaignCaseRepository(this._db);

  final WebStorageDatabase _db;

  @override
  Future<List<CampaignCaseRecord>> getAllCases() async {
    try {
      final db = _db.requireOpen('getAllCases');
      final txn = db.transaction(WebStorageDatabase.campaignCasesStore, idbModeReadOnly);
      final store = txn.objectStore(WebStorageDatabase.campaignCasesStore);
      final rawList = await store.getAll();
      await txn.completed;

      final records = rawList
          .map((item) => CampaignCaseRecord.fromJson(WebStorageDatabase.normalizeMap(item)))
          .toList()
        ..sort((a, b) => a.caseIndex.compareTo(b.caseIndex));
      return records;
    } on StorageException {
      rethrow;
    } catch (e, st) {
      debugPrint('[WebCampaignCaseRepository.getAllCases] $e\n$st');
      throw StorageException(
        operation: 'getAllCases',
        message: 'No se pudieron leer los expedientes guardados en el navegador.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> saveCases(List<CampaignCaseRecord> cases) async {
    try {
      final db = _db.requireOpen('saveCases');
      final txn = db.transaction(WebStorageDatabase.campaignCasesStore, idbModeReadWrite);
      final store = txn.objectStore(WebStorageDatabase.campaignCasesStore);
      for (final record in cases) {
        await store.put(record.toJson(), record.caseId);
      }
      await txn.completed;
    } on StorageException {
      rethrow;
    } catch (e, st) {
      debugPrint('[WebCampaignCaseRepository.saveCases] $e\n$st');
      throw StorageException(
        operation: 'saveCases',
        message: 'No se pudieron guardar los expedientes de campaña en el navegador.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<CampaignCaseRecord?> getCaseById(String caseId) async {
    final map = await _db.readMap(
      WebStorageDatabase.campaignCasesStore,
      caseId,
      operation: 'getCaseById',
      errorMessage: 'No se pudo leer el expediente solicitado en el navegador.',
    );
    if (map == null) return null;
    return CampaignCaseRecord.fromJson(map);
  }

  @override
  Future<void> clear() {
    return _db.clearStore(
      WebStorageDatabase.campaignCasesStore,
      operation: 'clearCampaignCases',
      errorMessage: 'No se pudieron limpiar los expedientes de campaña en el navegador.',
    );
  }
}
