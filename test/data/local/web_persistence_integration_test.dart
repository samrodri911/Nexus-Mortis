import 'package:flutter_test/flutter_test.dart';
import 'package:idb_shim/idb_client_memory.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/services/settings_storage.dart';
import 'package:nexus_mortis/core/services/settings_storage_web.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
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
  });
}
