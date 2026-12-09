import 'package:flutter_test/flutter_test.dart';
import 'package:idb_shim/idb_client_memory.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/services/settings_storage.dart';
import 'package:nexus_mortis/core/services/settings_storage_web.dart';
import 'package:nexus_mortis/data/local/local_storage_bundle.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/models/campaign_case_record.dart';
import 'package:nexus_mortis/data/local/web/web_achievement_repository.dart';
import 'package:nexus_mortis/data/local/web/web_active_game_repository.dart';
import 'package:nexus_mortis/data/local/web/web_campaign_case_repository.dart';
import 'package:nexus_mortis/data/local/web/web_progress_repository.dart';
import 'package:nexus_mortis/data/local/web/web_statistics_repository.dart';
import 'package:nexus_mortis/data/local/web/web_storage_database.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_progress.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/cell_annotation.dart';
import 'package:nexus_mortis/game/board/models/tool_mode.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_001.dart';
import 'package:nexus_mortis/game/puzzles/models/case_origin.dart';
import 'package:nexus_mortis/game/puzzles/services/case_campaign_service.dart';
import 'package:nexus_mortis/game/results/models/game_result.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/save_state/save_game_service.dart';
import 'package:nexus_mortis/game/statistics/models/player_statistics.dart';

class _FailingSettingsStorage implements SettingsStorage {
  bool shouldFail = true;
  String? stored;

  @override
  Future<String?> readRaw() async {
    if (shouldFail) {
      throw const StorageException(
        operation: 'readSettings',
        message: 'IndexedDB bloqueado en navegador privado',
      );
    }
    return stored;
  }

  @override
  Future<void> writeRaw(String encoded) async {
    if (shouldFail) {
      throw const StorageException(
        operation: 'writeSettings',
        message: 'Cuota de navegador excedida',
      );
    }
    stored = encoded;
  }
}

void main() {
  group('Web IndexedDB Persistencia (Integración)', () {
    test(
      'persiste y recupera progreso, partida activa, estadísticas, logros, campaña y configuración tras cerrar y reabrir IndexedDB',
      () async {
        final factory = newIdbFactoryMemory();
        const dbName = 'nexus_mortis_web_test_1';

        final db1 = await WebStorageDatabase.open(factory, dbName: dbName);
        final progressRepo1 = WebProgressRepository(db1);
        final activeGameRepo1 = WebActiveGameRepository(db1);
        final statsRepo1 = WebStatisticsRepository(db1);
        final achRepo1 = WebAchievementRepository(db1);
        final campaignRepo1 = WebCampaignCaseRepository(db1);

        // 1. Progreso
        final progress = PlayerProgress.empty().copyWithCompletion(
          caseId: 'case_001',
          earnedCoins: 60,
          earnedStars: 3,
        );
        await progressRepo1.saveProgress(progress);

        // 2. Partida activa real
        final board = BoardController.fromCase(demoCase001);
        final freeCells = <(int, int)>[];
        for (int r = 0; r < board.cells.length; r++) {
          for (int c = 0; c < board.cells[r].length; c++) {
            if (!board.cells[r][c].isBlocked) freeCells.add((r, c));
          }
        }
        final s0 = board.suspects[0];
        final s1 = board.suspects[1];

        board.selectSuspect(s0);
        board.setToolMode(ToolMode.candidate);
        board.toggleMark(freeCells[0].$1, freeCells[0].$2);
        board.confirmSelectedSuspect();

        board.selectSuspect(s1);
        board.toggleMark(freeCells[1].$1, freeCells[1].$2);
        board.setToolMode(ToolMode.eliminated);
        board.toggleMark(freeCells[2].$1, freeCells[2].$2);

        await SaveGameService(activeGameRepo1).saveCurrentGame(
          demoCase001.id,
          board,
          mistakes: 1,
          hintsUsed: 2,
          elapsedSeconds: 83,
          reviewedClueIds: const ['c1', 'c2'],
          purchasedHints: const ['Pista Web'],
          sessionStatusName: 'paused',
        );

        // 3. Estadísticas
        final stats = PlayerStatistics.empty().copyWithResult(
          GameResult(
            caseId: demoCase001.id,
            caseOrigin: CaseOrigin.campaign,
            solved: true,
            stars: 3,
            coinsEarned: 60,
            hintsUsed: 0,
            mistakes: 0,
            duration: const Duration(seconds: 83),
            difficulty: demoCase001.difficulty,
          ),
        );
        await statsRepo1.saveStatistics(stats);

        // 4. Logros (`saveAll` + `saveAchievement`)
        await achRepo1.saveAll([
          AchievementProgress(
            achievementId: 'first_case',
            currentValue: 1,
            isUnlocked: true,
            unlockedAt: DateTime(2026, 6, 1),
          ),
        ]);
        await achRepo1.saveAchievement(
          const AchievementProgress(
            achievementId: 'veteran_detective',
            currentValue: 3,
            isUnlocked: false,
          ),
        );

        // 5. Campaña procedural real
        final campaignService1 = CaseCampaignService(
          campaignCaseRepository: campaignRepo1,
        );
        await campaignService1.ensureBatchAvailable(progress);
        final generatedCases = await campaignService1.getAvailableCases();
        expect(generatedCases.length, equals(10));

        // 6. Configuración Web
        final settingsStorage1 = WebSettingsStorage(idbFactory: factory);
        final settings1 = NexusSettingsService.forTest(
          storage: settingsStorage1,
        );
        await settings1.update(
          const NexusSettings(
            sfxEnabled: false,
            sfxVolume: 0.45,
            bgmEnabled: true,
            bgmVolume: 0.25,
            hapticsEnabled: false,
            highlightClueKeywords: false,
          ),
        );

        // Simular cierre y reapertura / recarga del navegador
        db1.close();
        settingsStorage1.close();
        expect(db1.isOpen, isFalse);
        await Future<void>.delayed(Duration.zero);

        final db2 = await WebStorageDatabase.open(factory, dbName: dbName);
        addTearDown(db2.close);

        final loadedProgress = await WebProgressRepository(db2).loadProgress();
        expect(loadedProgress.coins, equals(progress.coins));
        expect(loadedProgress.totalStars, equals(3));
        expect(loadedProgress.completedCases['case_001']?.starsEarned, equals(3));

        final loadedGame =
            await SaveGameService(WebActiveGameRepository(db2)).loadGame();
        expect(loadedGame, isNotNull);
        expect(loadedGame!.caseId, equals(demoCase001.id));
        expect(loadedGame.mistakes, equals(1));
        expect(loadedGame.hintsUsed, equals(2));
        expect(loadedGame.elapsedSeconds, equals(83));
        expect(loadedGame.reviewedClueIds, equals(['c1', 'c2']));
        expect(loadedGame.purchasedHints, equals(['Pista Web']));

        final restoredBoard = BoardController.fromSaveState(demoCase001, loadedGame);
        expect(restoredBoard.isSuspectConfirmed(s0.id), isTrue);
        expect(
          restoredBoard.cells[freeCells[1].$1][freeCells[1].$2].candidateSuspectIds,
          contains(s1.id),
        );
        expect(
          restoredBoard.cells[freeCells[2].$1][freeCells[2].$2].annotation,
          equals(CellAnnotation.eliminated),
        );

        final loadedStats = await WebStatisticsRepository(db2).loadStatistics();
        expect(loadedStats.puzzlesSolved, equals(1));
        expect(loadedStats.totalPlayTime.inSeconds, equals(83));
        expect(loadedStats.bestStarsPerCase[demoCase001.id], equals(3));

        final loadedAch = await WebAchievementRepository(db2).loadAchievements();
        expect(loadedAch['first_case']?.isUnlocked, isTrue);
        expect(loadedAch['veteran_detective']?.currentValue, equals(3));

        final campaignService2 = CaseCampaignService(
          campaignCaseRepository: WebCampaignCaseRepository(db2),
        );
        final reloadedCases = await campaignService2.getAvailableCases();
        expect(reloadedCases.length, equals(10));
        expect(reloadedCases.first.id, equals(generatedCases.first.id));
        expect(reloadedCases.first.title, equals(generatedCases.first.title));
        expect(
          reloadedCases.first.solution.suspectPositions,
          equals(generatedCases.first.solution.suspectPositions),
        );

        final settingsStorage2 = WebSettingsStorage(idbFactory: factory);
        addTearDown(settingsStorage2.close);
        final settings2 = NexusSettingsService.forTest(
          storage: settingsStorage2,
        );
        await settings2.initialize();
        expect(settings2.current.sfxEnabled, isFalse);
        expect(settings2.current.sfxVolume, closeTo(0.45, 0.001));
        expect(settings2.current.bgmVolume, closeTo(0.25, 0.001));
        expect(settings2.current.hapticsEnabled, isFalse);
        expect(settings2.current.highlightClueKeywords, isFalse);
      },
    );

    test(
      'WebActiveGameRepository limpia snapshot corrupto en IndexedDB y retorna null sin bloquear',
      () async {
        final factory = newIdbFactoryMemory();
        final db = await WebStorageDatabase.open(
          factory,
          dbName: 'nexus_mortis_web_corrupt',
        );
        addTearDown(db.close);

        await db.putMap(
          WebStorageDatabase.activeGameStore,
          'default',
          <String, dynamic>{
            'caseId': 'case_001',
            'savedAt': DateTime(2026, 6, 1).toIso8601String(),
            'stateJson': '{JSON CORRUPTO!!!',
          },
          operation: 'seedCorrupt',
          errorMessage: 'seed',
        );

        final repo = WebActiveGameRepository(db);
        expect(await repo.loadGame(), isNull);
        expect(
          await db.readMap(
            WebStorageDatabase.activeGameStore,
            'default',
            operation: 'verifyCleared',
            errorMessage: 'verify',
          ),
          isNull,
        );
      },
    );

    test(
      'los 5 repositorios Web lanzan StorageException cuando IndexedDB está cerrado o inaccesible',
      () async {
        final factory = newIdbFactoryMemory();
        final db = await WebStorageDatabase.open(
          factory,
          dbName: 'nexus_mortis_web_closed',
        );
        final progressRepo = WebProgressRepository(db);
        final activeGameRepo = WebActiveGameRepository(db);
        final statsRepo = WebStatisticsRepository(db);
        final achRepo = WebAchievementRepository(db);
        final campaignRepo = WebCampaignCaseRepository(db);

        db.close();

        await expectLater(progressRepo.loadProgress(), throwsA(isA<StorageException>()));
        await expectLater(
          activeGameRepo.saveGame(
            ActiveGameState(
              caseId: 'case_001',
              cells: const [],
              savedAt: DateTime.now(),
            ),
          ),
          throwsA(isA<StorageException>()),
        );
        await expectLater(statsRepo.loadStatistics(), throwsA(isA<StorageException>()));
        await expectLater(achRepo.loadAchievements(), throwsA(isA<StorageException>()));
        await expectLater(campaignRepo.getAllCases(), throwsA(isA<StorageException>()));
      },
    );

    test('NexusSettingsService expone lastStorageError ante errores de almacenamiento y se recupera', () async {
      final failingStorage = _FailingSettingsStorage();
      final service = NexusSettingsService.forTest(storage: failingStorage);

      await service.initialize();
      expect(service.lastStorageError.value, isNotNull);

      await service.update(const NexusSettings(sfxEnabled: false));
      expect(service.lastStorageError.value, isNotNull);

      failingStorage.shouldFail = false;
      await service.persistCurrent();
      expect(service.lastStorageError.value, isNull);
      expect(failingStorage.stored, isNotNull);
    });

    test(
      'WebProgressRepository, WebStatisticsRepository y WebAchievementRepository recuperan corrupción parcial preservando datos válidos y sin bloquear por progreso válido + stats corruptas',
      () async {
        final factory = newIdbFactoryMemory();
        final db = await WebStorageDatabase.open(
          factory,
          dbName: 'nexus_mortis_web_partial_corruption',
        );
        addTearDown(db.close);

        // Progreso válido mezclado con entrada aislada sin caseId y otra con tipo inválido
        await db.putMap(
          WebStorageDatabase.progressStore,
          'default',
          <String, dynamic>{
            'coins': 640,
            'totalStars': 5,
            'completedCases': {
              'case_001': {'caseId': 'case_001', 'completed': true, 'starsEarned': 3},
              'case_missing_id': {'completed': true, 'starsEarned': 2},
              'case_bad_type': {'caseId': 'case_bad_type', 'completed': 'si', 'starsEarned': 2},
            },
          },
          operation: 'seedProgress',
          errorMessage: 'seed',
        );

        // Estadísticas con tipo incompatible en puzzlesSolved pero contadores válidos restantes
        await db.putMap(
          WebStorageDatabase.statisticsStore,
          'default',
          <String, dynamic>{
            'puzzlesSolved': 'no_es_numero',
            'totalPlayTimeSeconds': 320,
            'totalHintsUsed': 1,
            'totalCoinsEarned': 400,
            'totalStarsEarned': 9,
            'campaignCasesSolved': 3,
            'proceduralCasesSolved': 0,
            'bestStarsPerCase': {
              'case_001': 3,
              'case_corrupt': 'tres',
            },
          },
          operation: 'seedStats',
          errorMessage: 'seed',
        );

        // Logros con entrada válida y entrada corrupta
        await db.putMap(
          WebStorageDatabase.achievementsStore,
          'default',
          <String, dynamic>{
            'first_case': {
              'achievementId': 'first_case',
              'currentValue': 1,
              'isUnlocked': true,
              'unlockedAt': DateTime(2026, 6, 1).toIso8601String(),
            },
            'corrupt_ach': {
              'achievementId': 'corrupt_ach',
              'currentValue': 'cien',
              'isUnlocked': 'yes',
            },
          },
          operation: 'seedAch',
          errorMessage: 'seed',
        );

        final progressRepo = WebProgressRepository(db);
        final statsRepo = WebStatisticsRepository(db);
        final achRepo = WebAchievementRepository(db);

        final progress = await progressRepo.loadProgress();
        expect(progress.coins, 640);
        expect(progress.totalStars, 5);
        expect(progress.completedCases.keys, equals({'case_001'}));

        final stats = await statsRepo.loadStatistics();
        expect(stats.puzzlesSolved, 0);
        expect(stats.totalPlayTime.inSeconds, 320);
        expect(stats.campaignCasesSolved, 3);
        expect(stats.bestStarsPerCase, equals({'case_001': 3}));

        final achs = await achRepo.loadAchievements();
        expect(achs.keys, equals({'first_case'}));
        expect(achs['first_case']!.isUnlocked, isTrue);

        // Verificar que saveAll fusiona logros sin borrar los previos
        await achRepo.saveAll([
          const AchievementProgress(
            achievementId: 'first_3_stars',
            currentValue: 1,
            isUnlocked: true,
          ),
        ]);
        final mergedAchs = await achRepo.loadAchievements();
        expect(mergedAchs.keys, containsAll(['first_case', 'first_3_stars']));
      },
    );

    test(
      'IndexedDB recupera raíz corrupta (no-Map) limpiando solo el almacén afectado sin bloquear arranque ni tocar progreso válido',
      () async {
        final factory = newIdbFactoryMemory();
        final db = await WebStorageDatabase.open(
          factory,
          dbName: 'nexus_mortis_web_root_corrupt',
        );
        addTearDown(db.close);

        final progressRepo = WebProgressRepository(db);
        await progressRepo.saveProgress(
          PlayerProgress.empty().copyWithCompletion(
            caseId: 'case_001',
            earnedCoins: 100,
            earnedStars: 3,
          ),
        );

        // Escribir directamente un String corrupto en el store de estadísticas
        final rawDb = db.requireOpen('seedRaw');
        final txn = rawDb.transaction(WebStorageDatabase.statisticsStore, idbModeReadWrite);
        await txn.objectStore(WebStorageDatabase.statisticsStore).put('STRING_CORRUPTO', 'default');
        await txn.completed;

        final statsRepo = WebStatisticsRepository(db);
        final stats = await statsRepo.loadStatistics();
        expect(stats.puzzlesSolved, 0);
        expect(stats.bestStarsPerCase, isEmpty);

        // Progreso válido permanece completamente intacto
        final progress = await progressRepo.loadProgress();
        expect(progress.coins, 300);
        expect(progress.completedCases['case_001']?.starsEarned, 3);
      },
    );

    test(
      'si falla la reescritura del registro saneado tras corrupción parcial, la carga recuperada en memoria NO se bloquea',
      () async {
        final factory = newIdbFactoryMemory();
        final baseDb = await WebStorageDatabase.open(
          factory,
          dbName: 'nexus_mortis_web_rewrite_fail',
        );
        addTearDown(baseDb.close);

        await baseDb.putMap(
          WebStorageDatabase.progressStore,
          'default',
          <String, dynamic>{
            'coins': 'invalido',
            'totalStars': 3,
            'completedCases': {
              'case_001': {'caseId': 'case_001', 'completed': true, 'starsEarned': 3},
            },
          },
          operation: 'seed',
          errorMessage: 'seed',
        );

        final rawMap = await baseDb.readMap(
          WebStorageDatabase.progressStore,
          'default',
          operation: 'read',
          errorMessage: 'read',
        );
        expect(rawMap, isNotNull);

        final failingRewriteDb = _FailingWriteWebDb(baseDb);
        final repo = WebProgressRepository(failingRewriteDb);
        final recovered = await repo.loadProgress();
        expect(recovered.totalStars, 3);
        expect(recovered.completedCases.keys, equals({'case_001'}));
      },
    );

    test(
      'WebActiveGameRepository limpia raíz corrupta (no-Map) en active_game sin bloquear arranque',
      () async {
        final factory = newIdbFactoryMemory();
        final db = await WebStorageDatabase.open(
          factory,
          dbName: 'nexus_mortis_web_active_root_corrupt',
        );
        addTearDown(db.close);

        final rawDb = db.requireOpen('seedActiveCorrupt');
        final txn = rawDb.transaction(
          WebStorageDatabase.activeGameStore,
          idbModeReadWrite,
        );
        await txn
            .objectStore(WebStorageDatabase.activeGameStore)
            .put('NO_ES_UN_MAP', 'default');
        await txn.completed;

        final repo = WebActiveGameRepository(db);
        expect(await repo.loadGame(), isNull);

        // Verificar que la clave corrupta quedó eliminada
        final afterMap = await db.readMap(
          WebStorageDatabase.activeGameStore,
          'default',
          operation: 'verifyClean',
          errorMessage: 'verifyClean',
        );
        expect(afterMap, isNull);
      },
    );

    test(
      'WebCampaignCaseRepository descarta registros corruptos preservando expedientes válidos',
      () async {
        final factory = newIdbFactoryMemory();
        final db = await WebStorageDatabase.open(
          factory,
          dbName: 'nexus_mortis_web_campaign_corrupt',
        );
        addTearDown(db.close);

        final repo = WebCampaignCaseRepository(db);
        await repo.saveCases([
          const CampaignCaseRecord(
            caseId: 'case_001',
            caseIndex: 0,
            title: 'Caso válido',
            description: 'Desc',
            difficulty: 'easy',
            seed: 101,
            rows: 4,
            columns: 4,
            suspects: 4,
            objects: 2,
          ),
        ]);

        final rawDb = db.requireOpen('seedCampaignCorrupt');
        final txn = rawDb.transaction(
          WebStorageDatabase.campaignCasesStore,
          idbModeReadWrite,
        );
        await txn
            .objectStore(WebStorageDatabase.campaignCasesStore)
            .put('CORRUPT_ENTRY', 'case_corrupt_1');
        await txn.completed;

        final cases = await repo.getAllCases();
        expect(cases.length, equals(1));
        expect(cases.first.caseId, equals('case_001'));
        expect(await repo.getCaseById('case_corrupt_1'), isNull);
      },
    );

    test(
      'LocalStorageBundle.inMemory opera en modo sesión temporal (isEphemeral == true)',
      () async {
        final bundle = LocalStorageBundle.inMemory();
        expect(bundle.isEphemeral, isTrue);

        final initial = await bundle.progressRepository.loadProgress();
        expect(initial.coins, 200);

        final updated = initial.copyWithCompletion(
          caseId: 'case_001',
          earnedCoins: 50,
          earnedStars: 2,
        );
        await bundle.progressRepository.saveProgress(updated);
        expect((await bundle.progressRepository.loadProgress()).coins, 250);

        await bundle.activeGameRepository.saveGame(
          ActiveGameState(
            caseId: 'case_002',
            cells: const [],
            savedAt: DateTime(2026, 6, 1),
          ),
        );
        expect((await bundle.activeGameRepository.loadGame())?.caseId, 'case_002');
      },
    );
  });
}

class _FailingWriteWebDb implements WebStorageDatabase {
  _FailingWriteWebDb(this._inner);

  final WebStorageDatabase _inner;

  @override
  bool get isOpen => _inner.isOpen;

  @override
  Database requireOpen(String operation) => _inner.requireOpen(operation);

  @override
  void close() => _inner.close();

  @override
  Future<Map<String, dynamic>?> readMap(
    String storeName,
    String key, {
    required String operation,
    required String errorMessage,
  }) =>
      _inner.readMap(storeName, key, operation: operation, errorMessage: errorMessage);

  @override
  Future<void> putMap(
    String storeName,
    String key,
    Map<String, dynamic> value, {
    required String operation,
    required String errorMessage,
  }) async {
    throw StorageException(operation: operation, message: 'Escritura simulada fallida');
  }

  @override
  Future<void> deleteKey(
    String storeName,
    String key, {
    required String operation,
    required String errorMessage,
  }) =>
      _inner.deleteKey(storeName, key, operation: operation, errorMessage: errorMessage);

  @override
  Future<void> clearStore(
    String storeName, {
    required String operation,
    required String errorMessage,
  }) =>
      _inner.clearStore(storeName, operation: operation, errorMessage: errorMessage);
}
