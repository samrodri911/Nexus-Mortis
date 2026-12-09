import 'package:nexus_mortis/game/achievements/models/achievement_condition_type.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_definition.dart';

/// Catálogo declarativo de logros de Nexus Mortis.
///
/// Conserva todos los [id] históricos para compatibilidad con datos ya persistidos.
class DefaultAchievements {
  DefaultAchievements._();

  static const List<AchievementDefinition> all = [
    AchievementDefinition(
      id: 'first_case',
      title: 'Primer Caso',
      description: 'Resuelve tu primer caso de investigación.',
      iconName: 'search',
      conditionType: AchievementConditionType.puzzlesSolved,
      targetValue: 1,
      rewardCoins: 25,
    ),
    AchievementDefinition(
      id: 'solve_3_cases',
      title: 'Detective Novato',
      description: 'Resuelve 3 casos exitosamente.',
      iconName: 'badge',
      conditionType: AchievementConditionType.puzzlesSolved,
      targetValue: 3,
      rewardCoins: 25,
    ),
    AchievementDefinition(
      id: 'veteran_detective',
      title: 'Inspector Veterano',
      description: 'Resuelve 5 casos distintos de investigación.',
      iconName: 'explore',
      conditionType: AchievementConditionType.puzzlesSolved,
      targetValue: 5,
      rewardCoins: 50,
    ),
    AchievementDefinition(
      id: 'campaign_complete',
      title: 'Caso Cerrado',
      description: 'Completa el primer volumen de 10 expedientes de campaña.',
      iconName: 'military_tech',
      conditionType: AchievementConditionType.campaignComplete,
      targetValue: 10,
      rewardCoins: 50,
    ),
    AchievementDefinition(
      id: 'no_hints',
      title: 'Intuición Pura',
      description: 'Resuelve un caso sin utilizar pistas.',
      iconName: 'lightbulb',
      conditionType: AchievementConditionType.noHintsUsed,
      targetValue: 1,
      rewardCoins: 25,
    ),
    AchievementDefinition(
      id: 'solve_10_cases',
      title: 'Sin un rasguño',
      description: 'Completa un caso sin cometer ningún error.',
      iconName: 'shield',
      conditionType: AchievementConditionType.noMistakes,
      targetValue: 1,
      rewardCoins: 25,
    ),
    AchievementDefinition(
      id: 'first_3_stars',
      title: 'Perfección',
      description: 'Obtén 3 estrellas en un caso.',
      iconName: 'star',
      conditionType: AchievementConditionType.threeStarsCase,
      targetValue: 1,
      rewardCoins: 25,
    ),
    AchievementDefinition(
      id: 'master_stars',
      title: 'Constelación',
      description: 'Acumula un total de 15 estrellas.',
      iconName: 'auto_awesome',
      conditionType: AchievementConditionType.starsEarned,
      targetValue: 15,
      rewardCoins: 50,
    ),
  ];
}
