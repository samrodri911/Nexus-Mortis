/// Excepción controlada para fallos de inicialización, lectura, reconstrucción o escritura local.
class StorageException implements Exception {
  const StorageException({
    required this.operation,
    required this.message,
    this.cause,
    this.stackTrace,
  });

  final String operation;
  final String message;
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() =>
      'StorageException($operation): $message'
      '${cause != null ? ' [cause: $cause]' : ''}';
}

/// Indica datos locales corruptos o estructuralmente incompatibles que deben
/// sanearse sin confundirse con errores físicos/de conexión del almacenamiento.
class StorageCorruptDataException extends StorageException {
  const StorageCorruptDataException({
    required super.operation,
    required super.message,
    super.cause,
    super.stackTrace,
  });
}
