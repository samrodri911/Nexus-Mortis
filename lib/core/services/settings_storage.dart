import 'settings_storage_web.dart'
    if (dart.library.io) 'settings_storage_io.dart' as platform_storage;

/// Contrato mínimo de almacenamiento para preferencias locales de [NexusSettingsService].
abstract class SettingsStorage {
  Future<String?> readRaw();

  Future<void> writeRaw(String encoded);
}

/// Crea el almacenamiento por defecto adecuado para la plataforma actual
/// (`FileSettingsStorage` en móvil/escritorio, `WebSettingsStorage` en Web).
SettingsStorage createDefaultSettingsStorage() =>
    platform_storage.createPlatformSettingsStorage();
