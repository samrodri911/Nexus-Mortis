import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:nexus_mortis/data/local/isar_achievement_repository.dart';
import 'package:nexus_mortis/data/local/isar_active_game_repository.dart';
import 'package:nexus_mortis/data/local/isar_campaign_case_repository.dart';
import 'package:nexus_mortis/data/local/isar_database.dart';
import 'package:nexus_mortis/data/local/isar_progress_repository.dart';
import 'package:nexus_mortis/data/local/isar_statistics_repository.dart';
import 'package:nexus_mortis/data/local/models/active_game_entity.dart';
import 'package:nexus_mortis/data/local/models/case_progress_embedded.dart';
import 'package:nexus_mortis/data/local/models/player_progress_entity.dart';
import 'package:nexus_mortis/data/local/models/statistics_entity.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/models/campaign_case_record.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_progress.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/cell_annotation.dart';
import 'package:nexus_mortis/game/board/models/tool_mode.dart';
import 'package:nexus_mortis/game/progression/models/case_progress.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_001.dart';
import 'package:nexus_mortis/game/puzzles/models/case_origin.dart';
import 'package:nexus_mortis/game/results/models/game_result.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/save_state/save_game_service.dart';
import 'package:nexus_mortis/game/statistics/models/player_statistics.dart';

String? _findLocalIsarLibraryPath() {
  if (Platform.isWindows) {
    final localAppData = Platform.environment['LOCALAPPDATA'];
    if (localAppData != null) {
      final candidate =
          '$localAppData\\Pub\\Cache\\hosted\\pub.dev\\isar_flutter_libs-3.1.0+1\\windows\\isar.dll';
      if (File(candidate).existsSync()) return candidate;
    }
  } else if (Platform.isLinux) {
    final home = Platform.environment['HOME'];
    if (home != null) {
      final candidate =
          '$home/.pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/linux/libisar.so';
      if (File(candidate).existsSync()) return candidate;
    }
  }
  return null;
}

void main() {
  final libPath = _findLocalIsarLibraryPath();

  group(
    'Isar Persistencia Real (Integración)',
    () {
      late Directory tempDir;

      setUpAll(() async {
        await Isar.initializeIsarCore(
          libraries: {Abi.current(): libPath!},
          download: false,
        );
      });

      setUp(() async {
        tempDir = await Directory.systemTemp.createTemp('nexus_isar_integ_');
      });

      tearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      test('abre Isar, persiste y recupera progreso, partida con candidatos/X/confirmados, estadísticas, logros y campaña al reabrir', () async {
        final isar1 = await IsarDatabase.open(directoryPath: tempDir.path);
        final progressRepo1 = IsarProgressRepository(isar1);
        final activeGameRepo1 = IsarActiveGameRepository(isar1);
        final statsRepo1 = IsarStatisticsRepository(isar1);
        final achRepo1 = IsarAchievementRepository(isar1);
        final campaignRepo1 = IsarCampaignCaseRepository(isar1);

        // 1. Progreso
        const progress = PlayerProgress(
          coins: 340,
          totalStars: 9,
          completedCases: {
            'case_001': CaseProgress(
              caseId: 'case_001',
              completed: true,
              starsEarned: 3,
            ),
          },
        );
        await progressRepo1.saveProgress(progress);

        // 2. Partida activa real con candidatos, X, confirmados y métricas
        final board = BoardController.fromCase(demoCase001);
        final freeCells = <(int, int)>[];
        for (int r = 0; r < board.cells.length; r++) {
          for (int c = 0; c < board.cells[r].length; c++) {
            if (!board.cells[r][c].isBlocked) {
              freeCells.add((r, c));
            }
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

        final saveService1 = SaveGameService(activeGameRepo1);
        await saveService1.saveCurrentGame(
          demoCase001.id,
          board,
          mistakes: 2,
          hintsUsed: 1,
          elapsedSeconds: 47,
          reviewedClueIds: const ['c1'],
          purchasedHints: const ['Pista real'],
          sessionStatusName: 'playing',
        );

        // 3. Estadísticas
        final stats = PlayerStatistics.empty().copyWithResult(
          GameResult(
            caseId: 'case_001',
            caseOrigin: CaseOrigin.campaign,
            solved: true,
            stars: 3,
            coinsEarned: 100,
            hintsUsed: 1,
            mistakes: 0,
            duration: const Duration(seconds: 47),
            difficulty: demoCase001.difficulty,
          ),
        );
        await statsRepo1.saveStatistics(stats);

        // 4. Logros
        await achRepo1.saveAll([
          AchievementProgress(
            achievementId: 'first_case',
            currentValue: 1,
            isUnlocked: true,
            unlockedAt: DateTime(2026, 6, 1),
          ),
        ]);

        // 5. Campaña
        await campaignRepo1.saveCases([
          const CampaignCaseRecord(
            caseId: 'case_001',
            caseIndex: 0,
            title: 'Expediente #01',
            description: 'Desc',
            difficulty: 'easy',
            seed: 123,
            rows: 4,
            columns: 4,
            suspects: 3,
            objects: 2,
            caseJson: '{"id":"case_001"}',
          ),
        ]);

        await IsarDatabase.close(isar1);
        expect(isar1.isOpen, isFalse);

        // Simular reinicio completo de la app reabriendo Isar en el mismo directorio
        final isar2 = await IsarDatabase.open(directoryPath: tempDir.path);
        addTearDown(() => IsarDatabase.close(isar2));

        final loadedProgress = await IsarProgressRepository(isar2).loadProgress();
        expect(loadedProgress.coins, equals(340));
        expect(loadedProgress.totalStars, equals(9));
        expect(loadedProgress.completedCases['case_001']?.starsEarned, equals(3));

        final loadedGame = await SaveGameService(IsarActiveGameRepository(isar2)).loadGame();
        expect(loadedGame, isNotNull);
        expect(loadedGame!.caseId, equals(demoCase001.id));
        expect(loadedGame.mistakes, equals(2));
        expect(loadedGame.hintsUsed, equals(1));
        expect(loadedGame.elapsedSeconds, equals(47));
        expect(loadedGame.reviewedClueIds, equals(['c1']));
        expect(loadedGame.purchasedHints, equals(['Pista real']));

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

        final loadedStats = await IsarStatisticsRepository(isar2).loadStatistics();
        expect(loadedStats.puzzlesSolved, equals(1));
        expect(loadedStats.totalPlayTime.inSeconds, equals(47));

        final loadedAch = await IsarAchievementRepository(isar2).loadAchievements();
        expect(loadedAch['first_case']?.isUnlocked, isTrue);

        final loadedCampaign = await IsarCampaignCaseRepository(isar2).getAllCases();
        expect(loadedCampaign.length, equals(1));
        expect(loadedCampaign.first.caseId, equals('case_001'));
      });

      test('IsarActiveGameRepository recupera snapshot JSON corrupto sin bloquear y borra el registro dañado', () async {
        final isar = await IsarDatabase.open(directoryPath: tempDir.path);
        addTearDown(() => IsarDatabase.close(isar));

        await isar.writeTxn(() async {
          await isar.activeGameEntitys.put(
            ActiveGameEntity()
              ..id = 0
              ..caseId = 'case_001'
              ..stateJson = '{JSON CORRUPTO!!!'
              ..savedAt = DateTime.now(),
          );
        });

        final repo = IsarActiveGameRepository(isar);
        final loaded = await repo.loadGame();
        expect(loaded, isNull);
        expect(await isar.activeGameEntitys.get(0), isNull);
      });

      test('los repositorios Isar envuelven errores reales de almacenamiento en StorageException sin ocultarlos', () async {
        final isar = await IsarDatabase.open(directoryPath: tempDir.path);
        final progressRepo = IsarProgressRepository(isar);
        final activeGameRepo = IsarActiveGameRepository(isar);
        final statsRepo = IsarStatisticsRepository(isar);
        final achRepo = IsarAchievementRepository(isar);
        final campaignRepo = IsarCampaignCaseRepository(isar);

        await IsarDatabase.close(isar);

        await expectLater(
          progressRepo.loadProgress(),
          throwsA(isA<StorageException>()),
        );
        await expectLater(
          activeGameRepo.saveGame(
            ActiveGameState(
              caseId: 'c1',
              cells: const [],
              savedAt: DateTime.now(),
            ),
          ),
          throwsA(isA<StorageException>()),
        );
        await expectLater(
          statsRepo.loadStatistics(),
          throwsA(isA<StorageException>()),
        );
        await expectLater(
          achRepo.loadAchievements(),
          throwsA(isA<StorageException>()),
        );
        await expectLater(
          campaignRepo.getAllCases(),
          throwsA(isA<StorageException>()),
        );
      });

      test('IsarStatisticsRepository sanea bestStarsJson malformado o parcial preservando contadores y casos válidos', () async {
        final isar = await IsarDatabase.open(directoryPath: tempDir.path);
        addTearDown(() => IsarDatabase.close(isar));

        await isar.writeTxn(() async {
          await isar.statisticsEntitys.put(
            StatisticsEntity()
              ..id = 0
              ..puzzlesSolved = 4
              ..totalPlayTimeSeconds = 190
              ..totalHintsUsed = 2
              ..totalCoinsEarned = 260
              ..totalStarsEarned = 11
              ..campaignCasesSolved = 4
              ..proceduralCasesSolved = 0
              ..bestStarsJson = '{"case_001": 3, "case_bad": "tres", "case_002": 2}',
          );
        });

        final statsRepo = IsarStatisticsRepository(isar);
        final loaded = await statsRepo.loadStatistics();
        expect(loaded.puzzlesSolved, 4);
        expect(loaded.totalPlayTime.inSeconds, 190);
        expect(loaded.bestStarsPerCase, equals({'case_001': 3, 'case_002': 2}));

        // Siguiente carga lee el registro ya saneado en Isar
        final reloaded = await statsRepo.loadStatistics();
        expect(reloaded.bestStarsPerCase, equals({'case_001': 3, 'case_002': 2}));

        // JSON totalmente malformado conserva contadores válidos
        await isar.writeTxn(() async {
          await isar.statisticsEntitys.put(
            StatisticsEntity()
              ..id = 0
              ..puzzlesSolved = 5
              ..totalPlayTimeSeconds = 250
              ..totalHintsUsed = 1
              ..totalCoinsEarned = 300
              ..totalStarsEarned = 14
              ..campaignCasesSolved = 5
              ..proceduralCasesSolved = 0
              ..bestStarsJson = '{CORRUPTO',
          );
        });
        final afterMalformed = await statsRepo.loadStatistics();
        expect(afterMalformed.puzzlesSolved, 5);
        expect(afterMalformed.totalCoinsEarned, 300);
        expect(afterMalformed.bestStarsPerCase, isEmpty);
      });

      test('IsarProgressRepository preserva casos válidos cuando hay entradas corruptas aisladas', () async {
        final isar = await IsarDatabase.open(directoryPath: tempDir.path);
        addTearDown(() => IsarDatabase.close(isar));

        await isar.writeTxn(() async {
          await isar.playerProgressEntitys.put(
            PlayerProgressEntity()
              ..id = 0
              ..coins = 720
              ..totalStars = 3
              ..completedCases = [
                CaseProgressEmbedded()
                  ..caseId = 'case_001'
                  ..completed = true
                  ..starsEarned = 3,
                CaseProgressEmbedded()
                  ..caseId = ''
                  ..completed = true
                  ..starsEarned = 2,
                CaseProgressEmbedded()
                  ..caseId = 'case_bad_stars'
                  ..completed = true
                  ..starsEarned = 99,
              ],
          );
        });

        final progressRepo = IsarProgressRepository(isar);
        final loaded = await progressRepo.loadProgress();
        expect(loaded.coins, 720);
        expect(loaded.totalStars, 3);
        expect(loaded.completedCases.keys, equals({'case_001'}));

        // Verificar que la entidad persistida fue saneada preservando case_001
        final entityAfter = await isar.playerProgressEntitys.get(0);
        expect(entityAfter!.completedCases.length, 1);
        expect(entityAfter.completedCases.first.caseId, 'case_001');
      });
    },
    skip: libPath == null
        ? 'No se encontró isar.dll local sin descarga de red en el entorno.'
        : false,
  );
}
