import 'package:idb_shim/idb_browser.dart' show idbFactoryNative;
import 'package:nexus_mortis/data/local/local_storage_bundle.dart';
import 'package:nexus_mortis/data/local/web/web_achievement_repository.dart';
import 'package:nexus_mortis/data/local/web/web_active_game_repository.dart';
import 'package:nexus_mortis/data/local/web/web_campaign_case_repository.dart';
import 'package:nexus_mortis/data/local/web/web_progress_repository.dart';
import 'package:nexus_mortis/data/local/web/web_statistics_repository.dart';
import 'package:nexus_mortis/data/local/web/web_storage_database.dart';

/// Abre IndexedDB en Flutter Web usando [idbFactoryNative] (sin fallback silencioso a RAM)
/// y entrega los repositorios Web tras las interfaces compartidas de dominio.
Future<LocalStorageBundle> openLocalStorage() async {
  final db = await WebStorageDatabase.open(idbFactoryNative);
  return LocalStorageBundle(
    progressRepository: WebProgressRepository(db),
    activeGameRepository: WebActiveGameRepository(db),
    statisticsRepository: WebStatisticsRepository(db),
    achievementRepository: WebAchievementRepository(db),
    campaignCaseRepository: WebCampaignCaseRepository(db),
    onClose: () async => db.close(),
  );
}
