import 'package:nexus_mortis/data/models/campaign_case_record.dart';
import 'package:nexus_mortis/data/repositories/campaign_case_repository.dart';

/// Implementación en memoria de [CampaignCaseRepository] para testing y fallbacks.
class InMemoryCampaignCaseRepository implements CampaignCaseRepository {
  final List<CampaignCaseRecord> _cases = [];

  @override
  Future<List<CampaignCaseRecord>> getAllCases() async {
    _cases.sort((a, b) => a.caseIndex.compareTo(b.caseIndex));
    return List.unmodifiable(_cases);
  }

  @override
  Future<void> saveCases(List<CampaignCaseRecord> cases) async {
    for (final c in cases) {
      _cases.removeWhere((existing) => existing.caseId == c.caseId);
      _cases.add(c);
    }
  }

  @override
  Future<CampaignCaseRecord?> getCaseById(String caseId) async {
    for (final c in _cases) {
      if (c.caseId == caseId) return c;
    }
    return null;
  }

  @override
  Future<void> clear() async {
    _cases.clear();
  }
}
