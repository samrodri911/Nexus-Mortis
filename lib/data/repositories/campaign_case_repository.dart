import 'package:nexus_mortis/data/models/campaign_case_record.dart';

abstract class CampaignCaseRepository {
  /// Obtiene todos los casos generados de la campaña persistidos en orden.
  Future<List<CampaignCaseRecord>> getAllCases();

  /// Guarda una lista de casos generados de forma atómica.
  Future<void> saveCases(List<CampaignCaseRecord> cases);

  /// Obtiene un caso por su caseId lógico.
  Future<CampaignCaseRecord?> getCaseById(String caseId);

  /// Limpia la colección de casos (para testing).
  Future<void> clear();
}
