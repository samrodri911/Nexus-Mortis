import 'package:flutter/foundation.dart' show debugPrint;
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:nexus_mortis/data/local/models/achievements_entity.dart';
import 'package:nexus_mortis/data/local/models/active_game_entity.dart';
import 'package:nexus_mortis/data/local/models/campaign_case_entity.dart';
import 'package:nexus_mortis/data/local/models/player_progress_entity.dart';
import 'package:nexus_mortis/data/local/models/statistics_entity.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';

/// Gestiona la conexión y el ciclo de vida de la base de datos local Isar.
class IsarDatabase {
  IsarDatabase._();

  /// Inicializa la base de datos Isar y retorna su instancia.
  ///
  /// [directoryPath] permite inyectar un directorio específico en pruebas
  /// de integración sin depender de plugins de plataforma.
  static Future<Isar> open({String? directoryPath}) async {
    try {
      final path =
          directoryPath ?? (await getApplicationDocumentsDirectory()).path;
      return await Isar.open(
        [
          PlayerProgressEntitySchema,
          ActiveGameEntitySchema,
          StatisticsEntitySchema,
          AchievementsEntitySchema,
          CampaignCaseEntitySchema,
        ],
        directory: path,
      );
    } on StorageException {
      rethrow;
    } catch (e, st) {
      debugPrint('[IsarDatabase.open] Error abriendo Isar: $e\n$st');
      throw StorageException(
        operation: 'open',
        message: 'No se pudo abrir el almacenamiento local.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  /// Cierra de forma segura una instancia abierta de Isar.
  static Future<void> close(Isar? isar) async {
    if (isar == null || !isar.isOpen) return;
    try {
      await isar.close();
    } catch (e, st) {
      debugPrint('[IsarDatabase.close] Error cerrando Isar: $e\n$st');
    }
  }
}
