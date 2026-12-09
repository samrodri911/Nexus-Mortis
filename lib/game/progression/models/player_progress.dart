import 'package:nexus_mortis/game/progression/models/case_progress.dart';

/// Contenedor global del progreso del jugador en el metajuego.
///
/// Mantenido inmutable. Cada cambio genera una nueva instancia para
/// facilitar la reactividad con ValueNotifier.
class PlayerProgress {
  const PlayerProgress({
    required this.coins,
    required this.totalStars,
    required this.completedCases,
  });

  /// Constructor inicial para un jugador nuevo.
  factory PlayerProgress.empty() {
    return const PlayerProgress(
      coins: 200,
      totalStars: 0,
      completedCases: {},
    );
  }

  final int coins;
  final int totalStars;
  final Map<String, CaseProgress> completedCases;

  /// Retorna una nueva instancia con las recompensas aplicadas, conservando siempre la mejor calificación.
  PlayerProgress copyWithCompletion({
    required String caseId,
    required int earnedCoins,
    required int earnedStars,
  }) {
    final newCases = Map<String, CaseProgress>.from(completedCases);
    final prevStars = completedCases[caseId]?.starsEarned ?? 0;
    final bestStars = earnedStars > prevStars ? earnedStars : prevStars;
    final deltaStars = earnedStars > prevStars ? earnedStars - prevStars : 0;

    newCases[caseId] = CaseProgress(
      caseId: caseId,
      completed: true,
      starsEarned: bestStars,
    );

    return PlayerProgress(
      coins: coins + earnedCoins,
      totalStars: totalStars + deltaStars,
      completedCases: newCases,
    );
  }

  /// Retorna una nueva instancia restando monedas (para comprar pistas).
  PlayerProgress copyWithSpend(int amount) {
    return PlayerProgress(
      coins: coins - amount,
      totalStars: totalStars,
      completedCases: completedCases,
    );
  }

  /// Retorna una nueva instancia añadiendo monedas extras (recompensas, etc).
  PlayerProgress copyWithAdd(int amount) {
    return PlayerProgress(
      coins: coins + amount,
      totalStars: totalStars,
      completedCases: completedCases,
    );
  }

  factory PlayerProgress.fromJson(Map<String, dynamic> json) {
    return fromJsonSanitized(json).progress;
  }

  /// Deserializa preservando todos los campos y casos válidos aunque existan
  /// campos faltantes, tipos incompatibles o entradas aisladas corruptas.
  static ({PlayerProgress progress, bool hadCorruption}) fromJsonSanitized(
    Map<String, dynamic> json,
  ) {
    var hadCorruption = false;

    final rawCoins = json['coins'];
    var coins = 0;
    if (rawCoins is num && rawCoins.isFinite && rawCoins.toInt() >= 0) {
      coins = rawCoins.toInt();
    } else {
      hadCorruption = true;
    }

    final rawTotalStars = json['totalStars'];
    var totalStars = 0;
    if (rawTotalStars is num &&
        rawTotalStars.isFinite &&
        rawTotalStars.toInt() >= 0) {
      totalStars = rawTotalStars.toInt();
    } else {
      hadCorruption = true;
    }

    final completedCases = <String, CaseProgress>{};
    final rawCases = json['completedCases'];
    if (rawCases == null) {
      if (!json.containsKey('completedCases')) {
        hadCorruption = true;
      }
    } else if (rawCases is Map) {
      rawCases.forEach((key, value) {
        final parsed = CaseProgress.tryFromJson(value);
        if (parsed == null || (key is String && key != parsed.caseId)) {
          hadCorruption = true;
          return;
        }
        completedCases[parsed.caseId] = parsed;
      });
    } else {
      hadCorruption = true;
    }

    return (
      progress: PlayerProgress(
        coins: coins,
        totalStars: totalStars,
        completedCases: completedCases,
      ),
      hadCorruption: hadCorruption,
    );
  }

  Map<String, dynamic> toJson() {
    final casesMap = <String, dynamic>{};
    completedCases.forEach((key, value) {
      casesMap[key] = value.toJson();
    });

    return {
      'coins': coins,
      'totalStars': totalStars,
      'completedCases': casesMap,
    };
  }
}
