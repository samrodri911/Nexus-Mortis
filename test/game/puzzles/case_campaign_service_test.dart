import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/models/campaign_case_record.dart';
import 'package:nexus_mortis/data/repositories/in_memory_campaign_case_repository.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/puzzles/services/case_campaign_service.dart';

void main() {
  group('CaseCampaignService & Batch Generation', () {
    test('ensureBatchAvailable genera 10 casos procedurales persistidos (Niveles 0..9)', () async {
      final repo = InMemoryCampaignCaseRepository();
      final campaignService = CaseCampaignService(campaignCaseRepository: repo);

      await campaignService.ensureBatchAvailable(PlayerProgress.empty());
      final allCases = await campaignService.getAvailableCases();

      expect(allCases.length, equals(10)); // Lote inicial 100% procedural
      expect(allCases[0].id, equals('case_001'));
      expect(allCases[1].id, equals('case_002'));
      expect(allCases[2].id, equals('case_003'));
      expect(allCases[3].id, equals('case_004'));
      expect(allCases[9].id, equals('case_010'));
      for (final c in allCases) {
        expect(c.zoneTheme, isNotNull, reason: '${c.id} debe conservar zoneTheme');
      }
    });

    test('Casos generados persisten y se reconstruyen de forma idéntica', () async {
      final repo = InMemoryCampaignCaseRepository();
      final campaignService1 = CaseCampaignService(campaignCaseRepository: repo);
      await campaignService1.ensureBatchAvailable(PlayerProgress.empty());

      final case1Run1 = await campaignService1.getCase('case_001');
      expect(case1Run1, isNotNull);

      final campaignService2 = CaseCampaignService(campaignCaseRepository: repo);
      final case1Run2 = await campaignService2.getCase('case_001');

      expect(case1Run2, isNotNull);
      expect(case1Run2!.title, equals(case1Run1!.title));
      expect(case1Run2.boardRows, equals(case1Run1.boardRows));
      expect(case1Run2.solution.suspectPositions, equals(case1Run1.solution.suspectPositions));
      expect(case1Run2.killerId, equals(case1Run1.killerId));
      expect(case1Run2.victimId, equals(case1Run1.victimId));
    });
    test('Sanea automáticamente base de datos legacy con casos que empezaban en case_004', () async {
      final repo = InMemoryCampaignCaseRepository();
      // Simular base de datos legacy con case_004 como primer registro
      const legacyRecord = CampaignCaseRecord(
        caseId: 'case_004',
        caseIndex: 4,
        title: 'Expediente Legacy',
        description: '',
        difficulty: 'easy',
        seed: 123456,
        rows: 4,
        columns: 4,
        suspects: 3,
        objects: 2,
        requiredCaseId: 'case_003',
      );
      await repo.saveCases([legacyRecord]);

      final campaignService = CaseCampaignService(campaignCaseRepository: repo);
      final allCases = await campaignService.getAvailableCases();

      // Debe haber limpiado los casos legacy y regenerado desde case_001
      expect(allCases.isNotEmpty, isTrue);
      expect(allCases.first.id, equals('case_001'));
      expect(allCases.first.requiredCaseId, isNull);
    });

    test('caseJson corrupto conserva el registro original y lanza StorageException si no reconstruye fielmente', () async {
      final repo = InMemoryCampaignCaseRepository();
      final campaignService1 = CaseCampaignService(campaignCaseRepository: repo);
      await campaignService1.ensureBatchAvailable(PlayerProgress.empty());

      final stored = await repo.getAllCases();
      final originalTitle = stored.first.title;
      // Corromper JSON e invalidar título esperado para simular inconsistencia irrecuperable
      await repo.saveCases([
        stored.first.copyWith(
          caseJson: '{CORRUPT_JSON',
          title: 'Título Original Irreemplazable',
        ),
      ]);

      final campaignService2 = CaseCampaignService(campaignCaseRepository: repo);
      await expectLater(
        campaignService2.getAvailableCases(),
        throwsA(isA<StorageException>()),
      );

      // Precaución crítica: el registro original debe permanecer intacto (no borrado ni reemplazado)
      final after = await repo.getAllCases();
      expect(after.length, equals(stored.length));
      expect(after.first.caseJson, equals('{CORRUPT_JSON'));
      expect(after.first.title, isNot(equals(originalTitle)));
      expect(after.first.title, equals('Título Original Irreemplazable'));
    });

    test('caseJson corrupto reconstruye exactamente el caso cuando la semilla y metadatos coinciden', () async {
      final repo = InMemoryCampaignCaseRepository();
      final campaignService1 = CaseCampaignService(campaignCaseRepository: repo);
      await campaignService1.ensureBatchAvailable(PlayerProgress.empty());

      final before = await campaignService1.getCase('case_001');
      final entities = await repo.getAllCases();
      await repo.saveCases([
        entities.first.copyWith(caseJson: '{CORRUPT_JSON'),
      ]);

      final campaignService2 = CaseCampaignService(campaignCaseRepository: repo);
      final rebuilt = await campaignService2.getCase('case_001');

      expect(rebuilt, isNotNull);
      expect(rebuilt!.title, equals(before!.title));
      expect(rebuilt.solution.suspectPositions, equals(before.solution.suspectPositions));
    });
  });
}
