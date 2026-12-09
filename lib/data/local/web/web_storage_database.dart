import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:idb_shim/idb.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';

/// Gestiona la base de datos local en IndexedDB para Flutter Web.
///
/// Utiliza `idb_shim` sobre los contratos estándar de almacenamiento y envuelve
/// cualquier fallo real en [StorageException] sin ocultarlo.
class WebStorageDatabase {
  WebStorageDatabase._(this._db);

  static const String defaultDbName = 'nexus_mortis_db';
  static const String settingsDbName = 'nexus_mortis_settings_db';
  static const int _schemaVersion = 1;

  static const String progressStore = 'progress';
  static const String activeGameStore = 'active_game';
  static const String statisticsStore = 'statistics';
  static const String achievementsStore = 'achievements';
  static const String campaignCasesStore = 'campaign_cases';
  static const String settingsStore = 'settings';

  static const List<String> allStores = [
    progressStore,
    activeGameStore,
    statisticsStore,
    achievementsStore,
    campaignCasesStore,
    settingsStore,
  ];

  final Database _db;
  StreamSubscription<VersionChangeEvent>? _versionChangeSub;
  bool _isOpen = true;

  bool get isOpen => _isOpen;

  /// Abre (o crea) la base de datos IndexedDB con los 6 almacenes de objetos.
  static Future<WebStorageDatabase> open(
    IdbFactory factory, {
    String dbName = defaultDbName,
  }) async {
    try {
      final db = await factory.open(
        dbName,
        version: _schemaVersion,
        onUpgradeNeeded: (event) {
          final upgradeDb = event.database;
          for (final storeName in allStores) {
            if (!upgradeDb.objectStoreNames.contains(storeName)) {
              upgradeDb.createObjectStore(storeName);
            }
          }
        },
        onBlocked: (_) {
          debugPrint(
            '[WebStorageDatabase.open] Apertura de IndexedDB ($dbName) bloqueada por otra pestaña.',
          );
        },
      );
      final instance = WebStorageDatabase._(db);
      instance._versionChangeSub = db.onVersionChange.listen((_) {
        instance.close();
      });
      return instance;
    } catch (e, st) {
      debugPrint('[WebStorageDatabase.open] Error abriendo IndexedDB: $e\n$st');
      throw StorageException(
        operation: 'open',
        message: 'No se pudo abrir el almacenamiento local del navegador.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  /// Devuelve la conexión activa o lanza [StorageException] si ya fue cerrada.
  Database requireOpen(String operation) {
    if (!_isOpen) {
      throw StorageException(
        operation: operation,
        message: 'La base de datos local del navegador está cerrada.',
      );
    }
    return _db;
  }

  /// Lee un mapa JSON por clave dentro de una transacción `readonly`.
  Future<Map<String, dynamic>?> readMap(
    String storeName,
    String key, {
    required String operation,
    required String errorMessage,
  }) async {
    try {
      final db = requireOpen(operation);
      final txn = db.transaction(storeName, idbModeReadOnly);
      final store = txn.objectStore(storeName);
      final raw = await store.getObject(key);
      await txn.completed;
      if (raw == null) return null;
      return _normalizeJsonMap(raw);
    } on StorageException {
      rethrow;
    } on FormatException catch (e, st) {
      debugPrint('[WebStorageDatabase.$operation] Datos corruptos: $e\n$st');
      throw StorageCorruptDataException(
        operation: operation,
        message: errorMessage,
        cause: e,
        stackTrace: st,
      );
    } catch (e, st) {
      debugPrint('[WebStorageDatabase.$operation] $e\n$st');
      throw StorageException(
        operation: operation,
        message: errorMessage,
        cause: e,
        stackTrace: st,
      );
    }
  }

  /// Guarda o actualiza un mapa JSON bajo [key] dentro de una transacción `readwrite`.
  Future<void> putMap(
    String storeName,
    String key,
    Map<String, dynamic> value, {
    required String operation,
    required String errorMessage,
  }) async {
    try {
      final db = requireOpen(operation);
      final txn = db.transaction(storeName, idbModeReadWrite);
      final store = txn.objectStore(storeName);
      await store.put(value, key);
      await txn.completed;
    } on StorageException {
      rethrow;
    } catch (e, st) {
      debugPrint('[WebStorageDatabase.$operation] $e\n$st');
      throw StorageException(
        operation: operation,
        message: errorMessage,
        cause: e,
        stackTrace: st,
      );
    }
  }

  /// Elimina una entrada por clave dentro de una transacción `readwrite`.
  Future<void> deleteKey(
    String storeName,
    String key, {
    required String operation,
    required String errorMessage,
  }) async {
    try {
      final db = requireOpen(operation);
      final txn = db.transaction(storeName, idbModeReadWrite);
      final store = txn.objectStore(storeName);
      await store.delete(key);
      await txn.completed;
    } on StorageException {
      rethrow;
    } catch (e, st) {
      debugPrint('[WebStorageDatabase.$operation] $e\n$st');
      throw StorageException(
        operation: operation,
        message: errorMessage,
        cause: e,
        stackTrace: st,
      );
    }
  }

  /// Vacía un almacén completo dentro de una transacción `readwrite`.
  Future<void> clearStore(
    String storeName, {
    required String operation,
    required String errorMessage,
  }) async {
    try {
      final db = requireOpen(operation);
      final txn = db.transaction(storeName, idbModeReadWrite);
      final store = txn.objectStore(storeName);
      await store.clear();
      await txn.completed;
    } on StorageException {
      rethrow;
    } catch (e, st) {
      debugPrint('[WebStorageDatabase.$operation] $e\n$st');
      throw StorageException(
        operation: operation,
        message: errorMessage,
        cause: e,
        stackTrace: st,
      );
    }
  }

  /// Normaliza recursivamente mapas devueltos por IndexedDB/JS a `Map<String, dynamic>`.
  static Map<String, dynamic> normalizeMap(Object raw) => _normalizeJsonMap(raw);

  static Map<String, dynamic> _normalizeJsonMap(Object raw) {
    if (raw is Map<String, dynamic>) {
      return raw.map((k, v) => MapEntry(k, _normalizeJsonValue(v)));
    }
    if (raw is Map) {
      return raw.map(
        (k, v) => MapEntry(k.toString(), _normalizeJsonValue(v)),
      );
    }
    throw FormatException('Se esperaba un objeto Map en IndexedDB, recibido: ${raw.runtimeType}');
  }

  static dynamic _normalizeJsonValue(dynamic value) {
    if (value is Map) {
      return _normalizeJsonMap(value);
    }
    if (value is List) {
      return value.map(_normalizeJsonValue).toList();
    }
    return value;
  }

  void close() {
    if (!_isOpen) return;
    _isOpen = false;
    final sub = _versionChangeSub;
    _versionChangeSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    try {
      _db.close();
    } catch (e, st) {
      debugPrint('[WebStorageDatabase.close] Error cerrando IndexedDB: $e\n$st');
    }
  }
}
