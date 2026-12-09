/// Representa el progreso del jugador en un caso específico.
class CaseProgress {
  const CaseProgress({
    required this.caseId,
    required this.completed,
    required this.starsEarned,
  });

  final String caseId;
  final bool completed;
  final int starsEarned;

  factory CaseProgress.fromJson(Map<String, dynamic> json) {
    return CaseProgress(
      caseId: json['caseId'] as String,
      completed: json['completed'] as bool? ?? false,
      starsEarned: json['starsEarned'] as int? ?? 0,
    );
  }

  /// Parsea una entrada individual tolerando tipos incompatibles sin propagar [TypeError].
  static CaseProgress? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final rawCaseId = raw['caseId'];
    if (rawCaseId is! String || rawCaseId.trim().isEmpty) return null;

    final rawCompleted = raw['completed'];
    final bool completed;
    if (rawCompleted == null) {
      completed = false;
    } else if (rawCompleted is bool) {
      completed = rawCompleted;
    } else {
      return null;
    }

    final rawStars = raw['starsEarned'];
    final int starsEarned;
    if (rawStars == null) {
      starsEarned = 0;
    } else if (rawStars is num && rawStars.isFinite) {
      final parsed = rawStars.toInt();
      if (parsed < 0 || parsed > 3) return null;
      starsEarned = parsed;
    } else {
      return null;
    }

    return CaseProgress(
      caseId: rawCaseId,
      completed: completed,
      starsEarned: starsEarned,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'caseId': caseId,
      'completed': completed,
      'starsEarned': starsEarned,
    };
  }
}
