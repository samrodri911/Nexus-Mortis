/// Modelo puro e independiente de plataforma para persistir casos de campaña generados.
class CampaignCaseRecord {
  const CampaignCaseRecord({
    required this.caseId,
    required this.caseIndex,
    required this.title,
    required this.description,
    required this.difficulty,
    required this.seed,
    required this.rows,
    required this.columns,
    required this.suspects,
    required this.objects,
    this.difficultyScore = 0,
    this.caseJson,
    this.requiredCaseId,
  });

  final String caseId;
  final int caseIndex;
  final String title;
  final String description;
  final String difficulty;
  final int difficultyScore;
  final int seed;
  final int rows;
  final int columns;
  final int suspects;
  final int objects;
  final String? caseJson;
  final String? requiredCaseId;

  CampaignCaseRecord copyWith({
    String? caseId,
    int? caseIndex,
    String? title,
    String? description,
    String? difficulty,
    int? difficultyScore,
    int? seed,
    int? rows,
    int? columns,
    int? suspects,
    int? objects,
    String? caseJson,
    String? requiredCaseId,
  }) {
    return CampaignCaseRecord(
      caseId: caseId ?? this.caseId,
      caseIndex: caseIndex ?? this.caseIndex,
      title: title ?? this.title,
      description: description ?? this.description,
      difficulty: difficulty ?? this.difficulty,
      difficultyScore: difficultyScore ?? this.difficultyScore,
      seed: seed ?? this.seed,
      rows: rows ?? this.rows,
      columns: columns ?? this.columns,
      suspects: suspects ?? this.suspects,
      objects: objects ?? this.objects,
      caseJson: caseJson ?? this.caseJson,
      requiredCaseId: requiredCaseId ?? this.requiredCaseId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'caseId': caseId,
      'caseIndex': caseIndex,
      'title': title,
      'description': description,
      'difficulty': difficulty,
      'difficultyScore': difficultyScore,
      'seed': seed,
      'rows': rows,
      'columns': columns,
      'suspects': suspects,
      'objects': objects,
      if (caseJson != null) 'caseJson': caseJson,
      if (requiredCaseId != null) 'requiredCaseId': requiredCaseId,
    };
  }

  factory CampaignCaseRecord.fromJson(Map<String, dynamic> json) {
    return CampaignCaseRecord(
      caseId: json['caseId'] as String,
      caseIndex: (json['caseIndex'] as num).toInt(),
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      difficulty: json['difficulty'] as String? ?? 'medium',
      difficultyScore: (json['difficultyScore'] as num?)?.toInt() ?? 0,
      seed: (json['seed'] as num).toInt(),
      rows: (json['rows'] as num).toInt(),
      columns: (json['columns'] as num).toInt(),
      suspects: (json['suspects'] as num).toInt(),
      objects: (json['objects'] as num).toInt(),
      caseJson: json['caseJson'] as String?,
      requiredCaseId: json['requiredCaseId'] as String?,
    );
  }
}
