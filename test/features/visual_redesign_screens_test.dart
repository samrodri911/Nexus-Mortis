import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_theme.dart';
import 'package:nexus_mortis/data/repositories/achievement_repository.dart';
import 'package:nexus_mortis/data/repositories/statistics_repository.dart';
import 'package:nexus_mortis/features/results/results_page.dart';
import 'package:nexus_mortis/features/settings/settings_page.dart';
import 'package:nexus_mortis/features/statistics/statistics_page.dart';
import 'package:nexus_mortis/features/tutorial/tutorial_page.dart';
import 'package:nexus_mortis/game/achievements/definitions/default_achievements.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_progress.dart';
import 'package:nexus_mortis/game/achievements/services/achievement_service.dart';
import 'package:nexus_mortis/game/generator/models/generator_catalog.dart';
import 'package:nexus_mortis/game/puzzles/models/case_origin.dart';
import 'package:nexus_mortis/game/puzzles/models/puzzle_difficulty.dart';
import 'package:nexus_mortis/game/results/models/game_result.dart';
import 'package:nexus_mortis/game/statistics/models/player_statistics.dart';
import 'package:nexus_mortis/game/statistics/services/statistics_service.dart';
import 'package:nexus_mortis/game/visual/services/atlas_manager.dart';
import 'package:nexus_mortis/game/visual/services/atlas_registry.dart';
import 'package:nexus_mortis/game/visual/services/floor_catalog.dart';

class _MemStatsRepo implements StatisticsRepository {
  @override
  Future<void> clearStatistics() async {}

  @override
  Future<PlayerStatistics> loadStatistics() async => PlayerStatistics.empty();

  @override
  Future<void> saveStatistics(PlayerStatistics statistics) async {}
}

class _MemAchRepo implements AchievementRepository {
  @override
  Future<void> clearAchievements() async {}

  @override
  Future<Map<String, AchievementProgress>> loadAchievements() async => {};

  @override
  Future<void> saveAchievement(AchievementProgress progress) async {}

  @override
  Future<void> saveAll(List<AchievementProgress> progresses) async {}
}

void main() {
  group('Transformación Visual Integral — Nuevas Pantallas y Sistemas', () {
    testWidgets('StatisticsPage renderiza métricas del inspector y logros', (tester) async {
      final statsService = StatisticsService(
        _MemStatsRepo(),
        initialStatistics: const PlayerStatistics(
          puzzlesSolved: 7,
          totalPlayTime: Duration(hours: 1, minutes: 24),
          totalHintsUsed: 2,
          totalCoinsEarned: 450,
          totalStarsEarned: 19,
          campaignCasesSolved: 5,
          proceduralCasesSolved: 2,
          bestStarsPerCase: {'case_001': 3},
        ),
      );
      final achService = AchievementService(
        _MemAchRepo(),
        initialProgress: {
          'first_case': AchievementProgress(
            achievementId: 'first_case',
            currentValue: 1,
            isUnlocked: true,
            unlockedAt: DateTime(2026, 1, 1),
          ),
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: NexusTheme.build(),
          home: StatisticsPage(
            statisticsService: statsService,
            achievementService: achService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('REGISTRO DEL INSPECTOR'), findsOneWidget);
      expect(find.text('HOJA DE SERVICIO'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('19'), findsOneWidget);
      expect(find.text('1h 24m'), findsOneWidget);
      expect(find.text('Primer Caso'), findsOneWidget);
      expect(find.text('SELLADO'), findsOneWidget);
      expect(find.text('1 / ${DefaultAchievements.all.length}'), findsOneWidget);
    });

    testWidgets('SettingsPage permite alternar preferencias reactivamente', (tester) async {
      await NexusSettingsService.instance.update(const NexusSettings());

      await tester.pumpWidget(
        MaterialApp(
          theme: NexusTheme.build(),
          home: const SettingsPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('AJUSTES DEL DESPACHO'), findsOneWidget);
      expect(find.text('Efectos de Investigación (Foley)'), findsOneWidget);
      expect(find.text('Atmósfera de Cámara Noir'), findsOneWidget);

      final switches = find.byType(Switch);
      expect(switches, findsNWidgets(5));

      await tester.tap(switches.first);
      await tester.pumpAndSettle();
      expect(NexusSettingsService.instance.current.sfxEnabled, isFalse);
    });

    testWidgets('TutorialPage recorre los 5 capítulos del Manual del Detective', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: NexusTheme.build(),
          home: const TutorialPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('MANUAL DEL DETECTIVE'), findsOneWidget);
      expect(find.text('El Plano Arquitectónico'), findsOneWidget);

      await tester.tap(find.text('SIGUIENTE'));
      await tester.pumpAndSettle();
      expect(find.text('Lectura de Pistas Espaciales'), findsOneWidget);

      await tester.tap(find.text('SIGUIENTE'));
      await tester.pumpAndSettle();
      expect(find.text('Marcas, Descartes y Sellado'), findsOneWidget);

      await tester.tap(find.text('SIGUIENTE'));
      await tester.pumpAndSettle();
      expect(find.text('La Víctima y la Acusación Final'), findsOneWidget);

      await tester.tap(find.text('SIGUIENTE'));
      await tester.pumpAndSettle();
      expect(find.text('Ayudas, Calificación y Progreso'), findsOneWidget);
      expect(find.text('ENTENDIDO'), findsOneWidget);
    });

    test('FloorCatalog carga sprites reales desde floors_sheet.png (1024x512)', () async {
      final floorsDef = AtlasRegistry.instance.getAtlas('floors_general');
      expect(floorsDef, isNotNull);
      expect(floorsDef!.regions.length, equals(8));

      final loaded = await AtlasManager.instance.loadAtlas(floorsDef);
      expect(loaded.image.width, equals(1024));
      expect(loaded.image.height, equals(512));
      expect(loaded.validate().isValid, isTrue);

      for (final entry in FloorCatalog.instance.allEntries) {
        if (entry.atlasId == 'floors_general') {
          final sprite = AtlasManager.instance.getSprite(entry.atlasId!, entry.regionName!);
          expect(sprite, isNotNull, reason: 'Sprite missing for floor ${entry.id}');
        }
      }
    });

    test('SuspectVisualProfile asigna retratos únicos a los 8 sospechosos canónicos y a la víctima', () {
      final portraits = <String>{};
      for (final s in GeneratorCatalog.suspects) {
        final profile = SuspectVisualProfile.resolve(s.id, s.name);
        expect(profile.isVictim, isFalse);
        expect(portraits.add(profile.portraitAsset), isTrue,
            reason: 'Retrato duplicado para ${s.id}');
      }

      final victimProfile = SuspectVisualProfile.resolve('victim', 'Víctima', victimId: 'victim');
      expect(victimProfile.isVictim, isTrue);
      expect(victimProfile.portraitAsset, equals('assets/game/portraits/victim.png'));
    });

    testWidgets('ResultsPage se adapta sin overflow en pantallas compactas (360x640)', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: NexusTheme.build(),
          home: ResultsPage(
            result: const GameResult(
              caseId: 'case_001',
              caseOrigin: CaseOrigin.campaign,
              solved: true,
              stars: 3,
              coinsEarned: 100,
              hintsUsed: 0,
              mistakes: 0,
              duration: Duration(minutes: 2, seconds: 15),
              difficulty: PuzzleDifficulty.easy,
            ),
            unlockedAchievements: [DefaultAchievements.all.first],
            onContinue: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CASO RESUELTO'), findsOneWidget);
      expect(find.text('Expediente #01'), findsOneWidget);
      expect(find.text('+100 Monedas'), findsOneWidget);
      expect(find.text('+3 Estrellas'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ResultsPage distingue estrellas nuevas en rejugada, bono de logros y duración >= 1h', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: NexusTheme.build(),
          home: ResultsPage(
            result: const GameResult(
              caseId: 'case_002',
              caseOrigin: CaseOrigin.campaign,
              solved: true,
              stars: 3,
              coinsEarned: 0,
              hintsUsed: 0,
              mistakes: 0,
              duration: Duration(hours: 1, minutes: 5, seconds: 9),
              difficulty: PuzzleDifficulty.easy,
              newStarsEarned: 0,
              isReplay: true,
              achievementCoinsEarned: 25,
            ),
            unlockedAchievements: [DefaultAchievements.all.first],
            onContinue: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Expediente #02'), findsOneWidget);
      expect(find.text('1:05:09'), findsOneWidget);
      expect(find.text('+0 Monedas'), findsOneWidget);
      expect(find.text('+25 Logros'), findsOneWidget);
      expect(find.text('Récord mantenido'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
