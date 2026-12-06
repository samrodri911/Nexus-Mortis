import 'package:idb_shim/idb.dart';
import 'package:idb_shim/idb_browser.dart' show idbFactoryNative;
import 'package:nexus_mortis/core/services/settings_storage.dart';
import 'package:nexus_mortis/data/local/web/web_storage_database.dart';

SettingsStorage createPlatformSettingsStorage() => WebSettingsStorage();

/// Almacenamiento de configuración sobre IndexedDB para Flutter Web.
///
/// Usa una base de datos dedicada ([WebStorageDatabase.settingsDbName]) y
/// [idbFactoryNative] directamente para aislar su ciclo de vida del resto de
/// repositorios y no ocultar fallos detrás de un fallback volátil en RAM.
class WebSettingsStorage implements SettingsStorage {
  WebSettingsStorage({
    IdbFactory? idbFactory,
    this.dbName = WebStorageDatabase.settingsDbName,
  }) : _idbFactory = idbFactory ?? idbFactoryNative;

  static const String _recordKey = 'default';

  final IdbFactory _idbFactory;
  final String dbName;

  WebStorageDatabase? _db;
  Future<WebStorageDatabase>? _opening;

  Future<WebStorageDatabase> _ensureOpen() async {
    final existing = _db;
    if (existing != null && existing.isOpen) {
      return existing;
    }
    final inflight = _opening;
    if (inflight != null) {
      return inflight;
    }
    final future = WebStorageDatabase.open(_idbFactory, dbName: dbName).then((db) {
      _db = db;
      return db;
    }).whenComplete(() {
      _opening = null;
    });
    _opening = future;
    return future;
  }

  @override
  Future<String?> readRaw() async {
    final db = await _ensureOpen();
    final map = await db.readMap(
      WebStorageDatabase.settingsStore,
      _recordKey,
      operation: 'readSettings',
      errorMessage: 'No se pudo leer la configuración en el navegador.',
    );
    return map?['raw'] as String?;
  }

  @override
  Future<void> writeRaw(String encoded) async {
    final db = await _ensureOpen();
    await db.putMap(
      WebStorageDatabase.settingsStore,
      _recordKey,
      <String, dynamic>{'raw': encoded},
      operation: 'writeSettings',
      errorMessage: 'No se pudo guardar la configuración en el navegador.',
    );
  }

  void close() {
    final db = _db;
    _db = null;
    db?.close();
  }
}
