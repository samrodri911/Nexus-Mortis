import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:nexus_mortis/core/services/settings_storage.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:path_provider/path_provider.dart';

SettingsStorage createPlatformSettingsStorage() => FileSettingsStorage();

/// Almacenamiento atómico en archivo JSON para plataformas nativas (Android/iOS/Desktop).
class FileSettingsStorage implements SettingsStorage {
  FileSettingsStorage({this.directoryProvider});

  final Future<Directory> Function()? directoryProvider;

  Future<File> _resolveFile() async {
    final dir = directoryProvider != null
        ? await directoryProvider!()
        : await getApplicationDocumentsDirectory();
    return File('${dir.path}/nexus_mortis_settings.json');
  }

  @override
  Future<String?> readRaw() async {
    try {
      final file = await _resolveFile();
      if (!await file.exists()) return null;
      return await file.readAsString();
    } catch (e, st) {
      debugPrint('[FileSettingsStorage.readRaw] $e\n$st');
      throw StorageException(
        operation: 'readSettings',
        message: 'No se pudo leer la configuración local.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> writeRaw(String encoded) async {
    try {
      final file = await _resolveFile();
      await file.parent.create(recursive: true);
      final tmpFile = File('${file.path}.tmp');
      await tmpFile.writeAsString(encoded, flush: true);
      await tmpFile.rename(file.path);
    } catch (e, st) {
      debugPrint('[FileSettingsStorage.writeRaw] $e\n$st');
      throw StorageException(
        operation: 'writeSettings',
        message: 'No se pudo guardar la configuración local.',
        cause: e,
        stackTrace: st,
      );
    }
  }
}
